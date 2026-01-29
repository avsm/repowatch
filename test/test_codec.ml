(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

let test_decode_metadata () =
  let json =
    {|{
      "metadata": {
        "repo": "test/repo",
        "year": 2025,
        "week": 1,
        "week_start": "2025-01-01",
        "week_end": "2025-01-07",
        "cached_at": "2025-01-08T00:00:00"
      },
      "issues": [],
      "prs": [],
      "good_first_issues": [],
      "discussions": [],
      "releases": [],
      "users": []
    }|}
  in
  match Repowatch.Codec.decode_string json with
  | Ok data ->
      let m = Repowatch.Types.Week_data.metadata data in
      assert (Repowatch.Types.Metadata.repo m = "test/repo");
      assert (Repowatch.Types.Metadata.year m = 2025);
      assert (Repowatch.Types.Metadata.week m = 1);
      Printf.printf "test_decode_metadata: PASS\n"
  | Error e ->
      Printf.printf "test_decode_metadata: FAIL - %s\n" e;
      exit 1

let test_decode_issue () =
  let json =
    {|{
      "metadata": {
        "repo": "test/repo",
        "year": 2025,
        "week": 1,
        "week_start": "2025-01-01",
        "week_end": "2025-01-07",
        "cached_at": "2025-01-08T00:00:00"
      },
      "issues": [
        {
          "id": 123,
          "title": "Test issue",
          "url": "https://github.com/test/repo/issues/123",
          "user": "testuser",
          "created_at": "2025-01-01T00:00:00Z",
          "updated_at": "2025-01-02T00:00:00Z",
          "closed_at": null,
          "body": "This is a test issue",
          "labels": ["bug", "help wanted"],
          "state": "open",
          "comments": []
        }
      ],
      "prs": [],
      "good_first_issues": [],
      "discussions": [],
      "releases": [],
      "users": ["testuser"]
    }|}
  in
  match Repowatch.Codec.decode_string json with
  | Ok data ->
      let issues = Repowatch.Types.Week_data.issues data in
      assert (List.length issues = 1);
      let i = List.hd issues in
      assert (Repowatch.Types.Issue.id i = 123);
      assert (Repowatch.Types.Issue.title i = "Test issue");
      assert (Repowatch.Types.Issue.state i = "open");
      assert (Repowatch.Types.Issue.closed_at i = None);
      assert (List.length (Repowatch.Types.Issue.labels i) = 2);
      Printf.printf "test_decode_issue: PASS\n"
  | Error e ->
      Printf.printf "test_decode_issue: FAIL - %s\n" e;
      exit 1

let test_decode_pr () =
  let json =
    {|{
      "metadata": {
        "repo": "test/repo",
        "year": 2025,
        "week": 1,
        "week_start": "2025-01-01",
        "week_end": "2025-01-07",
        "cached_at": "2025-01-08T00:00:00"
      },
      "issues": [],
      "prs": [
        {
          "id": 456,
          "title": "Test PR",
          "url": "https://github.com/test/repo/pull/456",
          "user": "pruser",
          "created_at": "2025-01-01T00:00:00Z",
          "updated_at": "2025-01-02T00:00:00Z",
          "closed_at": null,
          "merged_at": null,
          "body": "This is a test PR",
          "labels": ["enhancement"],
          "state": "open",
          "comments": [],
          "additions": 100,
          "deletions": 50,
          "changed_files": 5,
          "mergeable": "MERGEABLE",
          "draft": false
        }
      ],
      "good_first_issues": [],
      "discussions": [],
      "releases": [],
      "users": ["pruser"]
    }|}
  in
  match Repowatch.Codec.decode_string json with
  | Ok data ->
      let prs = Repowatch.Types.Week_data.prs data in
      assert (List.length prs = 1);
      let p = List.hd prs in
      assert (Repowatch.Types.Pr.id p = 456);
      assert (Repowatch.Types.Pr.additions p = 100);
      assert (Repowatch.Types.Pr.deletions p = 50);
      assert (Repowatch.Types.Pr.changed_files p = 5);
      assert (not (Repowatch.Types.Pr.draft p));
      Printf.printf "test_decode_pr: PASS\n"
  | Error e ->
      Printf.printf "test_decode_pr: FAIL - %s\n" e;
      exit 1

let test_roundtrip () =
  let json =
    {|{
      "metadata": {
        "repo": "test/repo",
        "year": 2025,
        "week": 1,
        "week_start": "2025-01-01",
        "week_end": "2025-01-07",
        "cached_at": "2025-01-08T00:00:00"
      },
      "issues": [],
      "prs": [],
      "good_first_issues": [],
      "discussions": [],
      "releases": [],
      "users": []
    }|}
  in
  match Repowatch.Codec.decode_string json with
  | Ok data ->
      let encoded = Repowatch.Codec.encode_string data in
      (match Repowatch.Codec.decode_string encoded with
      | Ok data2 ->
          let m1 = Repowatch.Types.Week_data.metadata data in
          let m2 = Repowatch.Types.Week_data.metadata data2 in
          assert (Repowatch.Types.Metadata.repo m1 = Repowatch.Types.Metadata.repo m2);
          assert (Repowatch.Types.Metadata.year m1 = Repowatch.Types.Metadata.year m2);
          Printf.printf "test_roundtrip: PASS\n"
      | Error e ->
          Printf.printf "test_roundtrip: FAIL (decode after encode) - %s\n" e;
          exit 1)
  | Error e ->
      Printf.printf "test_roundtrip: FAIL (initial decode) - %s\n" e;
      exit 1

let test_stats () =
  let json =
    {|{
      "metadata": {
        "repo": "test/repo",
        "year": 2025,
        "week": 1,
        "week_start": "2025-01-01",
        "week_end": "2025-01-07",
        "cached_at": "2025-01-08T00:00:00"
      },
      "issues": [
        {
          "id": 1,
          "title": "Open issue",
          "url": "https://github.com/test/repo/issues/1",
          "user": "user1",
          "created_at": "2025-01-01T00:00:00Z",
          "updated_at": "2025-01-02T00:00:00Z",
          "closed_at": null,
          "body": "Open",
          "labels": [],
          "state": "open",
          "comments": []
        },
        {
          "id": 2,
          "title": "Closed issue",
          "url": "https://github.com/test/repo/issues/2",
          "user": "user2",
          "created_at": "2025-01-01T00:00:00Z",
          "updated_at": "2025-01-02T00:00:00Z",
          "closed_at": "2025-01-03T00:00:00Z",
          "body": "Closed",
          "labels": [],
          "state": "closed",
          "comments": []
        }
      ],
      "prs": [
        {
          "id": 10,
          "title": "Merged PR",
          "url": "https://github.com/test/repo/pull/10",
          "user": "user1",
          "created_at": "2025-01-01T00:00:00Z",
          "updated_at": "2025-01-02T00:00:00Z",
          "closed_at": "2025-01-03T00:00:00Z",
          "merged_at": "2025-01-03T00:00:00Z",
          "body": "Merged",
          "labels": [],
          "state": "closed",
          "comments": [],
          "additions": 50,
          "deletions": 25,
          "changed_files": 3,
          "mergeable": "UNKNOWN",
          "draft": false
        }
      ],
      "good_first_issues": [],
      "discussions": [],
      "releases": [],
      "users": ["user1", "user2"]
    }|}
  in
  match Repowatch.Codec.decode_string json with
  | Ok data ->
      let stats = Repowatch.Printer.compute_stats data in
      assert (stats.total_issues = 2);
      assert (stats.open_issues = 1);
      assert (stats.closed_issues = 1);
      assert (stats.total_prs = 1);
      assert (stats.merged_prs = 1);
      assert (stats.total_additions = 50);
      assert (stats.total_deletions = 25);
      assert (stats.total_users = 2);
      Printf.printf "test_stats: PASS\n"
  | Error e ->
      Printf.printf "test_stats: FAIL - %s\n" e;
      exit 1

let () =
  Printf.printf "Running repowatch codec tests...\n";
  test_decode_metadata ();
  test_decode_issue ();
  test_decode_pr ();
  test_roundtrip ();
  test_stats ();
  Printf.printf "All tests passed!\n"
