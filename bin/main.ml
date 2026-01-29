(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

open Cmdliner

let () =
  Fmt.set_style_renderer Fmt.stdout `Ansi_tty;
  Fmt.set_style_renderer Fmt.stderr `Ansi_tty;

  Eio_main.run @@ fun env ->
  Eio.Switch.run @@ fun sw ->
  let fs = env#fs in

  (* Helper to load data from either a file or directory *)
  let load_path path =
    let path_obj = Eio.Path.(fs / path) in
    match Eio.Path.kind ~follow:true path_obj with
    | `Regular_file -> (
        match Repowatch.Loader.load_file fs path with
        | Ok data -> ([data], [])
        | Error e -> ([], [(path, e)]))
    | `Directory ->
        Repowatch.Loader.load_directory_partial fs path
    | _ -> ([], [(path, "Not a file or directory")])
  in

  let xdg_term = Xdge.Cmd.term "repowatch" fs ~dirs:[ `Config; `Cache ] () in

  let info =
    Cmd.info "repowatch" ~version:"0.1.0"
      ~doc:"GitHub repository activity watcher and analyzer"
      ~man:
        [
          `S Manpage.s_description;
          `P
            "Repowatch parses and analyzes GitHub repository activity data \
             from JSON files in the ruminant format. It provides commands for \
             viewing issues, PRs, discussions, and releases with statistics \
             and filtering capabilities.";
          `S Manpage.s_commands;
          `P "Use $(b,repowatch COMMAND --help) for detailed help on each command.";
        ]
  in

  (* Path argument *)
  let path_arg =
    let doc = "Path to a JSON file or directory containing JSON files." in
    Arg.(required & pos 0 (some string) None & info [] ~docv:"PATH" ~doc)
  in

  let path_arg_opt =
    let doc = "Path to a JSON file or directory containing JSON files." in
    Arg.(value & pos 0 (some string) None & info [] ~docv:"PATH" ~doc)
  in

  (* Parse command *)
  let parse_cmd =
    let doc = "Parse and display GitHub activity data." in
    let info = Cmd.info "parse" ~doc in
    let term =
      let open Term.Syntax in
      let+ (_xdg, _) = xdg_term
      and+ path = path_arg
      and+ short =
        Arg.(value & flag & info [ "s"; "short" ] ~doc:"Show short output")
      and+ log_level = Logs_cli.level () in
      Logs.set_reporter (Logs_fmt.reporter ~app:Fmt.stdout ~dst:Fmt.stderr ());
      Logs.set_level log_level;

      let path_obj = Eio.Path.(fs / path) in
      match Eio.Path.kind ~follow:true path_obj with
      | `Regular_file -> (
          match Repowatch.Loader.load_file fs path with
          | Ok data ->
              if short then Fmt.pr "%a@." Repowatch.Printer.pp_week_summary data
              else Fmt.pr "%a@." Repowatch.Printer.pp_week_data data
          | Error e -> Fmt.epr "Error: %s@." e)
      | `Directory -> (
          match Repowatch.Loader.load_directory fs path with
          | Ok data_list ->
              List.iter
                (fun data ->
                  if short then
                    Fmt.pr "%a@.@." Repowatch.Printer.pp_week_summary data
                  else Fmt.pr "%a@.---@.@." Repowatch.Printer.pp_week_data data)
                data_list
          | Error errors ->
              List.iter
                (fun (file, e) -> Fmt.epr "Error in %s: %s@." file e)
                errors)
      | _ -> Fmt.epr "Error: %s is not a file or directory@." path
    in
    Cmd.v info term
  in

  (* Stats command *)
  let stats_cmd =
    let doc = "Show aggregate statistics for activity data." in
    let info = Cmd.info "stats" ~doc in
    let term =
      let open Term.Syntax in
      let+ (_xdg, _) = xdg_term
      and+ path = path_arg
      and+ compact =
        Arg.(value & flag & info [ "c"; "compact" ] ~doc:"Show compact output")
      and+ log_level = Logs_cli.level () in
      Logs.set_reporter (Logs_fmt.reporter ~app:Fmt.stdout ~dst:Fmt.stderr ());
      Logs.set_level log_level;

      let path_obj = Eio.Path.(fs / path) in
      match Eio.Path.kind ~follow:true path_obj with
      | `Regular_file -> (
          match Repowatch.Loader.load_file fs path with
          | Ok data ->
              let stats = Repowatch.Printer.compute_stats data in
              if compact then
                Fmt.pr "%a@." Repowatch.Printer.pp_stats_compact stats
              else Fmt.pr "%a@." Repowatch.Printer.pp_stats stats
          | Error e -> Fmt.epr "Error: %s@." e)
      | `Directory ->
          let data_list, errors = Repowatch.Loader.load_directory_partial fs path in
          if errors <> [] then
            List.iter
              (fun (file, e) -> Logs.warn (fun m -> m "Error in %s: %s" file e))
              errors;
          let stats_list = List.map Repowatch.Printer.compute_stats data_list in
          let stats = Repowatch.Printer.aggregate_stats stats_list in
          Fmt.pr "Aggregated statistics from %d files:@.@." (List.length data_list);
          if compact then Fmt.pr "%a@." Repowatch.Printer.pp_stats_compact stats
          else Fmt.pr "%a@." Repowatch.Printer.pp_stats stats
      | _ -> Fmt.epr "Error: %s is not a file or directory@." path
    in
    Cmd.v info term
  in

  (* Validate command *)
  let validate_cmd =
    let doc = "Validate JSON files against the expected schema." in
    let info = Cmd.info "validate" ~doc in
    let term =
      let open Term.Syntax in
      let+ (_xdg, _) = xdg_term
      and+ path = path_arg
      and+ log_level = Logs_cli.level () in
      Logs.set_reporter (Logs_fmt.reporter ~app:Fmt.stdout ~dst:Fmt.stderr ());
      Logs.set_level log_level;

      let path_obj = Eio.Path.(fs / path) in
      match Eio.Path.kind ~follow:true path_obj with
      | `Regular_file -> (
          match Repowatch.Loader.load_file fs path with
          | Ok _ -> Fmt.pr "OK: %s@." path
          | Error e -> Fmt.pr "FAIL: %s - %s@." path e)
      | `Directory ->
          let files = Repowatch.Loader.find_json_files fs path in
          let ok_count = ref 0 in
          let fail_count = ref 0 in
          List.iter
            (fun file ->
              match Repowatch.Loader.load_file fs file with
              | Ok _ ->
                  incr ok_count;
                  Fmt.pr "OK: %s@." file
              | Error e ->
                  incr fail_count;
                  Fmt.pr "FAIL: %s - %s@." file e)
            files;
          Fmt.pr "@.Validation complete: %d OK, %d FAILED@." !ok_count !fail_count
      | _ -> Fmt.epr "Error: %s is not a file or directory@." path
    in
    Cmd.v info term
  in

  (* List command - list repositories in a data directory *)
  let list_cmd =
    let doc = "List repositories in a ruminant data directory." in
    let info = Cmd.info "list" ~doc in
    let term =
      let open Term.Syntax in
      let+ (_xdg, _) = xdg_term
      and+ path = path_arg_opt
      and+ log_level = Logs_cli.level () in
      Logs.set_reporter (Logs_fmt.reporter ~app:Fmt.stdout ~dst:Fmt.stderr ());
      Logs.set_level log_level;

      let data_dir = Option.value path ~default:"." in
      let repos = Repowatch.Loader.find_repos fs data_dir in
      if repos = [] then Fmt.pr "No repositories found in %s@." data_dir
      else (
        Fmt.pr "Repositories in %s:@." data_dir;
        List.iter (fun r -> Fmt.pr "  %s@." r) repos)
    in
    Cmd.v info term
  in

  (* Issues command - list issues *)
  let issues_cmd =
    let doc = "List issues from activity data." in
    let info = Cmd.info "issues" ~doc in
    let term =
      let open Term.Syntax in
      let+ (_xdg, _) = xdg_term
      and+ path = path_arg
      and+ state =
        Arg.(
          value
          & opt (some string) None
          & info [ "state" ] ~docv:"STATE" ~doc:"Filter by state (open/closed)")
      and+ log_level = Logs_cli.level () in
      Logs.set_reporter (Logs_fmt.reporter ~app:Fmt.stdout ~dst:Fmt.stderr ());
      Logs.set_level log_level;

      let data_list, errors = load_path path in
      if errors <> [] then
        List.iter
          (fun (file, e) -> Logs.warn (fun m -> m "Error in %s: %s" file e))
          errors;

      let all_issues =
        List.concat_map Repowatch.Types.Week_data.issues data_list
      in
      let filtered =
        match state with
        | Some s ->
            List.filter (fun i -> Repowatch.Types.Issue.state i = s) all_issues
        | None -> all_issues
      in
      Fmt.pr "Issues (%d):@." (List.length filtered);
      List.iter
        (fun i -> Fmt.pr "  %a@." Repowatch.Printer.pp_issue_short i)
        filtered
    in
    Cmd.v info term
  in

  (* PRs command - list pull requests *)
  let prs_cmd =
    let doc = "List pull requests from activity data." in
    let info = Cmd.info "prs" ~doc in
    let term =
      let open Term.Syntax in
      let+ (_xdg, _) = xdg_term
      and+ path = path_arg
      and+ state =
        Arg.(
          value
          & opt (some string) None
          & info [ "state" ] ~docv:"STATE"
              ~doc:"Filter by state (open/closed/merged)")
      and+ draft =
        Arg.(value & flag & info [ "draft" ] ~doc:"Show only draft PRs")
      and+ log_level = Logs_cli.level () in
      Logs.set_reporter (Logs_fmt.reporter ~app:Fmt.stdout ~dst:Fmt.stderr ());
      Logs.set_level log_level;

      let data_list, errors = load_path path in
      if errors <> [] then
        List.iter
          (fun (file, e) -> Logs.warn (fun m -> m "Error in %s: %s" file e))
          errors;

      let all_prs = List.concat_map Repowatch.Types.Week_data.prs data_list in
      let filtered =
        all_prs
        |> (fun prs ->
             match state with
             | Some "merged" ->
                 List.filter
                   (fun p -> Option.is_some (Repowatch.Types.Pr.merged_at p))
                   prs
             | Some s ->
                 List.filter (fun p -> Repowatch.Types.Pr.state p = s) prs
             | None -> prs)
        |> fun prs ->
        if draft then List.filter Repowatch.Types.Pr.draft prs else prs
      in
      Fmt.pr "Pull Requests (%d):@." (List.length filtered);
      List.iter
        (fun p -> Fmt.pr "  %a@." Repowatch.Printer.pp_pr_short p)
        filtered
    in
    Cmd.v info term
  in

  (* Sync command - sync repository data from GitHub *)
  let sync_cmd =
    let doc = "Sync repository data from GitHub." in
    let info =
      Cmd.info "sync" ~doc
        ~man:
          [
            `S Manpage.s_description;
            `P
              "Sync repository activity data from GitHub's GraphQL and REST \
               APIs. Data is filtered by ISO week and saved in the ruminant \
               JSON format.";
            `S Manpage.s_examples;
            `P "Sync current week for all configured repositories:";
            `Pre "  repowatch sync";
            `P "Sync a specific repository:";
            `Pre "  repowatch sync ocaml/ocaml";
            `P "Sync a specific week:";
            `Pre "  repowatch sync -w 3 -y 2024 ocaml/ocaml";
            `P "Update existing data (for daily cron jobs):";
            `Pre "  repowatch sync --update";
            `P
              "The --update flag merges new activity with existing cached \
               data, making it ideal for keeping the current week up-to-date \
               via daily cron jobs.";
          ]
    in
    let term =
      let open Term.Syntax in
      let+ (_xdg, _) = xdg_term
      and+ repos =
        Arg.(
          value & pos_all string []
          & info [] ~docv:"REPO" ~doc:"Repositories to sync (owner/repo format)")
      and+ week =
        Arg.(
          value
          & opt (some int) None
          & info [ "w"; "week" ] ~docv:"WEEK"
              ~doc:"ISO week number (default: current)")
      and+ year =
        Arg.(
          value
          & opt (some int) None
          & info [ "y"; "year" ] ~docv:"YEAR" ~doc:"Year (default: current)")
      and+ weeks_back =
        Arg.(
          value & opt int 1
          & info [ "n"; "weeks" ] ~docv:"N"
              ~doc:"Number of weeks to sync (default: 1)")
      and+ output_dir =
        Arg.(
          value
          & opt (some string) None
          & info [ "o"; "output" ] ~docv:"DIR"
              ~doc:"Output directory (default: from config or data/gh)")
      and+ force =
        Arg.(value & flag & info [ "f"; "force" ] ~doc:"Force re-sync even if cached")
      and+ update =
        Arg.(
          value & flag
          & info [ "u"; "update" ]
              ~doc:
                "Incremental update mode. Merge new data with existing cached \
                 data. Useful for daily cron jobs to update the current week.")
      and+ log_level = Logs_cli.level () in
      Logs.set_reporter (Logs_fmt.reporter ~app:Fmt.stdout ~dst:Fmt.stderr ());
      Logs.set_level log_level;

      (* Load config *)
      let config =
        match Repowatch.Config.load_xdg_opt ~fs with
        | Some c -> c
        | None -> Repowatch.Config.default
      in

      (* Determine output directory *)
      let out_dir =
        match output_dir with
        | Some d -> d
        | None -> Repowatch.Config.Sync.output_dir (Repowatch.Config.sync config)
      in

      (* Get GitHub token *)
      let github_config = Repowatch.Config.github config in
      match Repowatch.Config.Github.get_token github_config with
      | None ->
          Fmt.epr
            "Error: GitHub token not found. Set %s environment variable.@."
            (Repowatch.Config.Github.token_env github_config)
      | Some token -> (
          (* Create GitHub client *)
          let client = Repowatch.Github.create ~sw ~env ~token in

          (* Determine which repositories to sync *)
          let repos_to_sync =
            if repos = [] then
              (* Use configured repositories *)
              let configured = Repowatch.Config.repositories config in
              if configured = [] then (
                Fmt.epr
                  "Error: No repositories specified and none configured.@.";
                Fmt.epr "Use: repowatch sync owner/repo@.";
                Fmt.epr "Or add repositories to your config file.@.";
                [])
              else
                List.map
                  (fun r ->
                    ( Repowatch.Config.Repository.owner r,
                      Repowatch.Config.Repository.repo r ))
                  configured
            else
              (* Parse command-line repos *)
              List.filter_map
                (fun s ->
                  match String.split_on_char '/' s with
                  | [ owner; repo ] -> Some (owner, repo)
                  | _ ->
                      Fmt.epr "Warning: Invalid repository format: %s@." s;
                      None)
                repos
          in

          if repos_to_sync = [] then ()
          else
            (* Determine week(s) to sync *)
            let current_week = Repowatch.Week.current ~clock:env#clock in
            let target_week =
              match (week, year) with
              | Some w, Some y -> Repowatch.Week.of_year_week ~year:y ~week:w
              | Some w, None ->
                  Repowatch.Week.of_year_week
                    ~year:(Repowatch.Week.year current_week)
                    ~week:w
              | None, Some y ->
                  Repowatch.Week.of_year_week ~year:y
                    ~week:(Repowatch.Week.week current_week)
              | None, None -> current_week
            in

            let weeks_to_sync =
              if weeks_back <= 1 then [ target_week ]
              else
                let rec build_list acc n w =
                  if n <= 0 then List.rev acc
                  else build_list (w :: acc) (n - 1) (Repowatch.Week.prev w)
                in
                build_list [] weeks_back target_week
            in

            (* Sync each repository *)
            List.iter
              (fun (owner, repo) ->
                Fmt.pr "Syncing %s/%s...@." owner repo;
                List.iter
                  (fun week ->
                    let week_str = Repowatch.Week.to_string week in
                    (* Check if already cached *)
                    let cached =
                      if force then None
                      else
                        Repowatch.Storage.load_week ~fs ~base_dir:out_dir ~owner
                          ~repo ~week
                    in
                    (* Determine sync mode based on flags *)
                    let should_sync, existing_data =
                      match (cached, force, update) with
                      | Some data, false, true ->
                          (* Update mode: merge with existing *)
                          (true, Some data)
                      | Some _, false, false ->
                          (* Cached and not forcing: skip *)
                          (false, None)
                      | _, true, _ ->
                          (* Force: full re-sync *)
                          (true, None)
                      | None, _, true ->
                          (* Update mode but no existing: full sync *)
                          (true, None)
                      | None, _, false ->
                          (* No cache: full sync *)
                          (true, None)
                    in
                    if not should_sync then
                      Fmt.pr "  %s: cached (use -f to re-sync)@." week_str
                    else (
                      let mode_str =
                        if Option.is_some existing_data then "updating"
                        else "syncing"
                      in
                      Fmt.pr "  %s: %s...@." week_str mode_str;
                      let on_progress p =
                        let phase_str =
                          match p.Repowatch.Sync.phase with
                          | `Issues_prs -> "issues/PRs"
                          | `Discussions -> "discussions"
                          | `Releases -> "releases"
                          | `Users -> "users"
                        in
                        Fmt.pr "    %s page %d@." phase_str p.current
                      in
                      let result =
                        Repowatch.Sync.sync_week_incremental ~client ~owner
                          ~repo ~week ~existing:existing_data ~on_progress ()
                      in
                      match result with
                      | Error e ->
                          Fmt.epr "    Error: %a@." Repowatch.Github.pp_error e
                      | Ok result ->
                          (* Save the data *)
                          Repowatch.Storage.save_week ~fs ~base_dir:out_dir
                            ~owner ~repo ~week ~data:result.week_data;
                          Fmt.pr
                            "    Done: %d issues, %d PRs, %d pages fetched@."
                            result.issues_fetched result.prs_fetched
                            result.pages_fetched;
                          (match result.rate_limit_remaining with
                          | Some remaining ->
                              Fmt.pr "    Rate limit remaining: %d@." remaining
                          | None -> ())))
                  weeks_to_sync)
              repos_to_sync)
    in
    Cmd.v info term
  in

  (* Repos command - list configured repositories *)
  let repos_cmd =
    let doc = "List configured repositories." in
    let info = Cmd.info "repos" ~doc in
    let term =
      let open Term.Syntax in
      let+ (_xdg, _) = xdg_term and+ log_level = Logs_cli.level () in
      Logs.set_reporter (Logs_fmt.reporter ~app:Fmt.stdout ~dst:Fmt.stderr ());
      Logs.set_level log_level;

      match Repowatch.Config.load_xdg_opt ~fs with
      | None -> Fmt.pr "No configuration file found.@."
      | Some config ->
          let repos = Repowatch.Config.repositories config in
          if repos = [] then Fmt.pr "No repositories configured.@."
          else (
            Fmt.pr "Configured repositories:@.";
            List.iter
              (fun r ->
                let group =
                  match Repowatch.Config.Repository.group r with
                  | Some g -> Printf.sprintf " [%s]" g
                  | None -> ""
                in
                Fmt.pr "  %s%s@." (Repowatch.Config.Repository.full_name r) group)
              repos)
    in
    Cmd.v info term
  in

  (* Status command - show sync status for configured repositories *)
  let status_cmd =
    let doc = "Show sync status for repositories." in
    let info = Cmd.info "status" ~doc in
    let term =
      let open Term.Syntax in
      let+ (_xdg, _) = xdg_term
      and+ output_dir =
        Arg.(
          value
          & opt (some string) None
          & info [ "o"; "output" ] ~docv:"DIR" ~doc:"Data directory")
      and+ log_level = Logs_cli.level () in
      Logs.set_reporter (Logs_fmt.reporter ~app:Fmt.stdout ~dst:Fmt.stderr ());
      Logs.set_level log_level;

      let config =
        match Repowatch.Config.load_xdg_opt ~fs with
        | Some c -> c
        | None -> Repowatch.Config.default
      in

      let out_dir =
        match output_dir with
        | Some d -> d
        | None -> Repowatch.Config.Sync.output_dir (Repowatch.Config.sync config)
      in

      let repos = Repowatch.Config.repositories config in
      if repos = [] then Fmt.pr "No repositories configured.@."
      else (
        let current_week = Repowatch.Week.current ~clock:env#clock in
        Fmt.pr "Sync status (current week: %s):@.@."
          (Repowatch.Week.to_string current_week);
        List.iter
          (fun r ->
            let owner = Repowatch.Config.Repository.owner r in
            let repo = Repowatch.Config.Repository.repo r in
            let cached_weeks =
              Repowatch.Storage.list_cached_weeks ~fs ~base_dir:out_dir ~owner
                ~repo
            in
            let has_current =
              List.exists (Repowatch.Week.equal current_week) cached_weeks
            in
            let status =
              if has_current then "up-to-date" else "needs sync"
            in
            Fmt.pr "  %s/%s: %s (%d weeks cached)@." owner repo status
              (List.length cached_weeks))
          repos)
    in
    Cmd.v info term
  in

  (* Init command - create a default config file *)
  let init_cmd =
    let doc = "Initialize a new configuration file." in
    let info = Cmd.info "init" ~doc in
    let term =
      let open Term.Syntax in
      let+ (xdg, _) = xdg_term
      and+ force =
        Arg.(
          value & flag
          & info [ "f"; "force" ] ~doc:"Overwrite existing config")
      and+ log_level = Logs_cli.level () in
      Logs.set_reporter (Logs_fmt.reporter ~app:Fmt.stdout ~dst:Fmt.stderr ());
      Logs.set_level log_level;

      let config_dir = Xdge.config_dir xdg in
      Repowatch.Storage.ensure_dir config_dir;
      let config_path = Eio.Path.(config_dir / "config.toml") in

      let exists =
        try
          ignore (Eio.Path.load config_path);
          true
        with _ -> false
      in

      if exists && not force then
        Fmt.pr "Config file already exists: %a@.Use -f to overwrite.@."
          Eio.Path.pp config_path
      else (
        let default_content =
          {|# Repowatch configuration file

[github]
token_env = "GITHUB_TOKEN"

[sync]
output_dir = "data/gh"
max_pages = 20
early_exit_pages = 5

[cache]
ttl_hours = 24

# Add repositories to watch:
# [[repositories]]
# owner = "ocaml"
# repo = "ocaml"
# group = "core"
#
# [[repositories]]
# owner = "ocaml"
# repo = "dune"
# group = "tooling"
|}
        in
        Eio.Path.save ~create:(`Or_truncate 0o644) config_path default_content;
        Fmt.pr "Created config file: %a@." Eio.Path.pp config_path)
    in
    Cmd.v info term
  in

  let default_term =
    let open Term.Syntax in
    let+ _ = xdg_term and+ _ = Logs_cli.level () in
    `Help (`Pager, None)
  in
  let default_term = Term.ret default_term in

  let cmd =
    Cmd.group info ~default:default_term
      [
        parse_cmd;
        stats_cmd;
        validate_cmd;
        list_cmd;
        issues_cmd;
        prs_cmd;
        sync_cmd;
        repos_cmd;
        status_cmd;
        init_cmd;
      ]
  in

  exit (Cmd.eval cmd)
