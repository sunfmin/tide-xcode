# jq -j -f scripts/plan.jq turns the task lists from QA, simulator tests
# and the benchmark into one independent Ringmaster job per finding.
# Never let a diagnostic in the body start another task.
def body:
    if type == "array" then join("\n") else . end
    | gsub("\r"; "\n") | gsub("(?<prefix>^|\n)[ \t]*==="; "\(.prefix)> ===");

.tasks | to_entries | map(
    (.key + 1) as $n | .value
    | if (.kind | test("\\A[a-z0-9-]+\\z")) and all(.files[]; test("[,\r\n]") | not)
      then "=== \(.kind)-\($n)\nfiles: \(.files | join(", "))\nkind: \(.kind)\n\n" +
           "\(.summary | body)\n\n\(.steps | body)\n\nDone when \(.accept | body)\n"
      else error("invalid plan kind or file name") end
) | join("\n")
