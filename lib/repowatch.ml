(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** Repowatch - GitHub repository activity watcher and analyzer.

    This library provides types and utilities for parsing and analyzing
    GitHub repository activity data in the ruminant JSON format. *)

module Types = Types
module Codec = Codec
module Loader = Loader
module Config = Config
module Printer = Printer
module Week = Week
module Graphql_types = Graphql_types
module Graphql_codec = Graphql_codec
module Graphql = Graphql
module Filter = Filter
module Transform = Transform
module Github = Github
module Storage = Storage
module Users = Users
module Sync = Sync
