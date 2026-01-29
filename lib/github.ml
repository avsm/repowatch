(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

type error =
  | Rate_limited of { reset_at : float }
  | Unauthorized
  | Forbidden
  | Not_found
  | Server_error of int
  | Network_error of string
  | Parse_error of string

let pp_error fmt = function
  | Rate_limited { reset_at } ->
      Format.fprintf fmt "Rate limited (resets at %f)" reset_at
  | Unauthorized -> Format.fprintf fmt "Unauthorized (401)"
  | Forbidden -> Format.fprintf fmt "Forbidden (403)"
  | Not_found -> Format.fprintf fmt "Not found (404)"
  | Server_error code -> Format.fprintf fmt "Server error (%d)" code
  | Network_error msg -> Format.fprintf fmt "Network error: %s" msg
  | Parse_error msg -> Format.fprintf fmt "Parse error: %s" msg

type rate_limit = {
  mutable remaining : int option;
  mutable reset_at : float option;
}

type t = {
  session : Requests.t;
  clock : float Eio.Time.clock_ty Eio.Resource.t;
  rate_limit : rate_limit;
}

let graphql_endpoint = "https://api.github.com/graphql"
let rest_base = "https://api.github.com"

let create ~sw ~env ~token =
  let session =
    Requests.create ~sw env
    |> fun s -> Requests.set_auth s (Requests.Auth.bearer ~token)
    |> fun s -> Requests.set_default_header s "Accept" "application/json"
    |> fun s -> Requests.set_default_header s "User-Agent" "repowatch/1.0"
  in
  let clock = env#clock in
  let rate_limit = { remaining = None; reset_at = None } in
  { session; clock; rate_limit }

let create_from_env ~sw ~env =
  match Sys.getenv_opt "GITHUB_TOKEN" with
  | Some token -> Ok (create ~sw ~env ~token)
  | None -> Error "GITHUB_TOKEN environment variable not set"

let update_rate_limits t headers =
  (match Requests.Headers.get_string "X-RateLimit-Remaining" headers with
  | Some s -> (
      try t.rate_limit.remaining <- Some (int_of_string s) with _ -> ())
  | None -> ());
  match Requests.Headers.get_string "X-RateLimit-Reset" headers with
  | Some s -> (
      try t.rate_limit.reset_at <- Some (float_of_string s) with _ -> ())
  | None -> ()

let rate_limit_remaining t = t.rate_limit.remaining
let rate_limit_reset t = t.rate_limit.reset_at

let handle_response t response =
  let headers = Requests.Response.headers response in
  update_rate_limits t headers;
  let status = Requests.Response.status_code response in
  match status with
  | 200 | 201 ->
      let body = Requests.Response.text response in
      Ok body
  | 401 -> Error Unauthorized
  | 403 ->
      (* Check if it's rate limiting *)
      let remaining = t.rate_limit.remaining in
      let reset_at = t.rate_limit.reset_at in
      if remaining = Some 0 then
        Error (Rate_limited { reset_at = Option.value reset_at ~default:0.0 })
      else Error Forbidden
  | 404 -> Error Not_found
  | code when code >= 500 -> Error (Server_error code)
  | code -> Error (Server_error code)

let with_retry ~clock ~max_attempts f =
  let rec loop attempt =
    match f () with
    | Ok _ as result -> result
    | Error (Server_error _) when attempt < max_attempts ->
        let delay = Float.pow 2.0 (Float.of_int attempt) in
        Eio.Time.sleep clock delay;
        loop (attempt + 1)
    | Error _ as err -> err
  in
  loop 0

let graphql t ~query ~variables =
  let body = Graphql.build_request_body ~query ~variables in
  with_retry ~clock:t.clock ~max_attempts:3 (fun () ->
      try
        let response =
          Requests.post t.session graphql_endpoint
            ~headers:
              (Requests.Headers.empty
              |> Requests.Headers.content_type Requests.Mime.json)
            ~body:(Requests.Body.of_string Requests.Mime.json body)
        in
        handle_response t response
      with
      | Eio.Io (Eio.Net.E (Eio.Net.Connection_failure _), _) as exn ->
          Error (Network_error (Printexc.to_string exn))
      | exn -> Error (Network_error (Printexc.to_string exn)))

let get_releases t ~owner ~repo ~page =
  let url =
    Printf.sprintf "%s/repos/%s/%s/releases?page=%d&per_page=100" rest_base
      owner repo page
  in
  with_retry ~clock:t.clock ~max_attempts:3 (fun () ->
      try
        let response = Requests.get t.session url in
        handle_response t response
      with exn -> Error (Network_error (Printexc.to_string exn)))

let get_user t ~username =
  let url = Printf.sprintf "%s/users/%s" rest_base username in
  with_retry ~clock:t.clock ~max_attempts:3 (fun () ->
      try
        let response = Requests.get t.session url in
        handle_response t response
      with exn -> Error (Network_error (Printexc.to_string exn)))
