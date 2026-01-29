(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** Configuration file handling for repowatch.

    Configuration is stored in TOML format. The default location follows
    XDG conventions: [$XDG_CONFIG_HOME/repowatch/config.toml]. *)

(** {1 Repository Configuration} *)

module Repository : sig
  type t
  (** A repository to watch. *)

  val make : owner:string -> repo:string -> ?group:string -> unit -> t
  (** Create a repository configuration. *)

  val owner : t -> string
  (** Repository owner. *)

  val repo : t -> string
  (** Repository name. *)

  val group : t -> string option
  (** Optional group name for categorization. *)

  val full_name : t -> string
  (** Full name in "owner/repo" format. *)
end

(** {1 GitHub Configuration} *)

module Github : sig
  type t
  (** GitHub API configuration. *)

  val make : ?token_env:string -> unit -> t
  (** Create GitHub configuration.

      @param token_env Name of environment variable containing the token
                       (default: "GITHUB_TOKEN") *)

  val token_env : t -> string
  (** Environment variable name for the GitHub token. *)

  val get_token : t -> string option
  (** Attempt to read the token from the environment. *)
end

(** {1 Cache Configuration} *)

module Cache : sig
  type t
  (** Cache configuration. *)

  val make : ?directory:string -> ?ttl_hours:int -> unit -> t
  (** Create cache configuration.

      @param directory Cache directory path (default: uses XDG cache dir)
      @param ttl_hours Hours before cached data is considered stale (default: 24) *)

  val directory : t -> string option
  (** Cache directory path. None means use XDG default. *)

  val ttl_hours : t -> int
  (** Time-to-live in hours for cached data. *)
end

(** {1 Sync Configuration} *)

module Sync : sig
  type t
  (** Sync operation configuration. *)

  val make :
    ?output_dir:string ->
    ?max_pages:int ->
    ?early_exit_pages:int ->
    unit ->
    t
  (** Create sync configuration.

      @param output_dir Output directory for synced data (default: "data/gh")
      @param max_pages Maximum pages to fetch per query (default: 20)
      @param early_exit_pages Pages without activity before stopping (default: 5) *)

  val output_dir : t -> string
  (** Output directory for synced data. *)

  val max_pages : t -> int
  (** Maximum GraphQL pages to fetch. *)

  val early_exit_pages : t -> int
  (** Pages without relevant activity before early exit. *)
end

(** {1 Configuration} *)

type t
(** Complete repowatch configuration. *)

val make :
  ?github:Github.t ->
  ?repositories:Repository.t list ->
  ?cache:Cache.t ->
  ?sync:Sync.t ->
  unit ->
  t
(** Create a configuration with optional components. *)

val default : t
(** Default configuration with no repositories. *)

val github : t -> Github.t
(** GitHub configuration. *)

val repositories : t -> Repository.t list
(** List of repositories to watch. *)

val cache : t -> Cache.t
(** Cache configuration. *)

val sync : t -> Sync.t
(** Sync configuration. *)

(** {1 Loading and Saving} *)

val codec : t Tomlt.t
(** TOML codec for configuration. *)

val load_from_path : Eio.Fs.dir_ty Eio.Path.t -> t
(** Load configuration from a path. Raises on error. *)

val load_from_path_opt : Eio.Fs.dir_ty Eio.Path.t -> t option
(** Load configuration from a path, returning None on error. *)

val load_xdg : fs:Eio.Fs.dir_ty Eio.Path.t -> t
(** Load configuration from XDG config directory. Raises if not found. *)

val load_xdg_opt : fs:Eio.Fs.dir_ty Eio.Path.t -> t option
(** Load configuration from XDG config directory, returning None if not found. *)

val config_dir : fs:Eio.Fs.dir_ty Eio.Path.t -> Eio.Fs.dir_ty Eio.Path.t
(** Get the XDG configuration directory for repowatch. *)
