# Test the Merged Code Before a Merge

## Bring the branch up to date before the merge

A branch that passes its own pipeline can still break the default branch. Another merge
request can change a type or a function that the branch uses, in lines that the branch
does not touch. Git then shows no conflict, and the pipeline of the branch tests the old
code.

Before you merge a merge request or a pull request, or before you tell the user that it
is ready to merge, do these steps:

   1. Fetch the remote.
   2. Count the commits that the default branch has and the branch does not have:

      ```bash
      git fetch origin && git rev-list --count HEAD..origin/master
      ```

   3. If the count is not 0, rebase the branch on the default branch, or merge the default
      branch into it. Use the method that the project uses.
   4. Run the checks of the project again, for example `npm run standards` and the tests.
   5. Push only on the user's yes, and wait for the new pipeline to pass.

Use the name of the default branch of the project in place of `master`.

## Also apply this rule

   * When a review is done. A review reads the branch on its own base, so it cannot find
     an error that comes from a newer commit of the default branch.
   * When a merge request stays open for more than a day. Check again just before the
     merge, not only when the merge request opens.
   * When an orchestrator session tracks the merge requests of other sessions. Ask each
     session to do these steps before the merge.

## Report the project settings

If the project does not test the merged code itself, tell the user once. These settings
do that on GitLab:

   * Merged results pipelines.
   * The fast-forward merge method, or "Merge commit with semi-linear history".
   * "Pipelines must succeed".

A change to these settings is the decision of the maintainers of the project.

## Why

A merge request kept a base that was 11 days old. In that time, another
merge request made a field optional. Both merge requests passed their own pipelines, and
GitLab showed no conflict. After the merge, `tsc` failed on `master`, and the pipeline
skipped the production deploy for every later merge until a fix merged.
