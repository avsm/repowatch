(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** JSON codecs for GitHub activity data types.

    This module provides jsont codecs for encoding and decoding the types
    defined in {!Types}. *)

(** {1 Codecs} *)

val metadata : Types.Metadata.t Jsont.t
(** Codec for {!Types.Metadata.t}. *)

val issue : Types.Issue.t Jsont.t
(** Codec for {!Types.Issue.t}. *)

val pr : Types.Pr.t Jsont.t
(** Codec for {!Types.Pr.t}. *)

val discussion : Types.Discussion.t Jsont.t
(** Codec for {!Types.Discussion.t}. *)

val asset : Types.Asset.t Jsont.t
(** Codec for {!Types.Asset.t}. *)

val release : Types.Release.t Jsont.t
(** Codec for {!Types.Release.t}. *)

val week_data : Types.Week_data.t Jsont.t
(** Codec for {!Types.Week_data.t}. *)

(** {1 Decoding} *)

val decode_string : string -> (Types.Week_data.t, string) result
(** Decode a JSON string to week data. *)

val decode_file :
  Eio.Fs.dir_ty Eio.Path.t -> string -> (Types.Week_data.t, string) result
(** Decode a JSON file to week data. *)

(** {1 Encoding} *)

val encode_string : Types.Week_data.t -> string
(** Encode week data to a JSON string. *)
