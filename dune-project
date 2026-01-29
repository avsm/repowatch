(lang dune 3.20)

(name repowatch)

(generate_opam_files true)

(source
 (github avsm/repowatch))

(authors "Anil Madhavapeddy <anil@recoil.org>")

(maintainers "Anil Madhavapeddy <anil@recoil.org>")

(license ISC)

(documentation "https://avsm.github.io/repowatch")

(package
 (name repowatch)
 (synopsis "GitHub repository activity watcher and analyzer")
 (description
  "Repowatch parses and analyzes GitHub repository activity data from JSON files. It provides a CLI for viewing issues, PRs, discussions, and releases with statistics and filtering capabilities.")
 (depends
  (ocaml (>= 5.2.0))
  (dune (>= 3.20))
  (eio_main (>= 1.2))
  (jsont (>= 0.1.0))
  (tomlt (>= 0.1.0))
  (xdge (>= 0.1.0))
  (cmdliner (>= 1.3.0))
  (logs (>= 0.7.0))
  (fmt (>= 0.9.0))
  (ptime (>= 1.0.0))
  (odoc :with-doc)))
