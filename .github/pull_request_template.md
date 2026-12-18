Refs #<!-- issue number, e.g. #54 -->

## Summary
<!-- 1–3 bullets: what this PR changes and why. -->
-

## Changes
<!-- Per module: SmartSpace_Backend / smartspace_client / smartspace_staff / smartspace_admin / mobile_shared -->
-

## Implementation
<!-- Key decisions, patterns followed, trade-offs. -->
-

## Testing
<!-- Commands actually run and their result. Delete lines that do not apply. -->
- `npm run backend:test:native` —
- `npm run shared:test:native` —
- `npm run client:test:native` —
- `npm run staff:test:native` —
- `npm run admin:test:native` —
- `flutter analyze` —
- Manual check (device / screen / role):

## Screenshots
<!-- Required for UI changes: Light and Dark mode. Delete if no UI change. -->

## Risk
<!-- Possible regressions, migration, conflicts with other PRs. Write "None" if none. -->
-

## AI usage
<!-- Tool used, which files/parts were AI-generated, what the author changed. Write "None" if not used. -->
-

## Author checklist
- [ ] Matches the issue / acceptance criteria; no unrelated changes
- [ ] Follows layer architecture (UI → State → Business Logic → Repository → API); shared code in `mobile_shared`
- [ ] Null safety, error handling and edge cases covered
- [ ] All user-facing text uses L10n (vi + en); no hardcoded strings or colors
- [ ] UI checked in Light and Dark mode
- [ ] No secrets, credentials or personal data committed; input validated and authorization checked
- [ ] Tests added/updated; CI passes
- [ ] Commit messages follow Conventional Commits with issue code
- [ ] AI-generated code reviewed and understood by the author

## Reviewer checklist
<!-- Filled by the reviewer (not the author) before Approve. -->
- [ ] Read all changed files in "Files changed"
- [ ] Logic is correct for the issue; edge cases handled
- [ ] Architecture, L10n, Light/Dark and security items above verified
- [ ] CI is green; ran locally if needed (`gh pr checkout <number>`)
- [ ] Review summary written in "Review changes" (what was checked, result)
