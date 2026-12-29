# Release verification

## 2.2.3 — Stable candidate

- Accepted beta source: `b2b6d840b56da555e8fd487f03e66974c9229e09` (PR #4).
- Owner functional QA: **6/6 PASS** — Series Info via focused Return, click and Cmd-I; Movie Info all three paths; Back restoration; More Like This, Resume and Season Rail.
- Release tooling: PR #3 at `b2b32af21512c23456c51663139f749037238714`; offline 30/30 PASS, with prior real 2.2.2 universal installer and all five GitHub asset digests verified read-only.
- [x] Accepted functional scope frozen; numeric package/diagnostic version updated.
- [x] Portable UI, keyboard, workflow and asset validation.
- [ ] Mac universal candidate build, Foundation and Preview Presentation suites, architecture/signature/archive checks.
- [ ] Accept the exact universal installer (not a separately built native QA package); record source SHA, installer SHA256 and SHA256SUMS.txt SHA256 independently.
- [ ] Confirm distribution rights and explicit owner publication approval.
- [ ] Create/upload one draft, verify all five assets, publish without rebuilding; re-verify all five before and after main advancement.
- [ ] Public Latest, tag, main, published asset digests verified; archive superseded local builds safely.
- [ ] Independent clean-machine and Intel runtime certification (not claimed by universal architecture checks).

## 2.2.2 — Previous Stable record

- Public release ID: `499073124`; tag and frozen source `de4239dd37e3e9362af0419bf1efa1723ea593ce`.
- Installer SHA256: `4a0c37a9aa489fe9ffc39277a400a41ac94cc7a61b7c7ff9aa51f1cf3f018817`.
- Manifest SHA256: `4f93076c435f98094a2138ecc2f2bd014955647fa644554594e95ddc4fa67928`.
- All five user-preserved assets match GitHub sizes/digests and the new local verifier, including both Mach-O slices. Published package was not rebuilt, replaced or edited. The release API did not report GitHub-enforced immutability.

## Historical record — Stable 2.1.3

- [x] Beta.4 owner acceptance 18/18 (12 core, 6 regression); macOS development CI 50123206040.
- [x] RC1 owner acceptance 4/4 on exact immutable installer; explicit approval.
- [x] Candidate CI success, attempt 1; archive, manifest, package identity and all five asset digests verified.
- [x] No-rebuild promotion; public Latest, tag and main at frozen candidate verified before documentation-only follow-up.
- [ ] Independent clean-machine and Intel runtime certification.

Published 2026-12-17T18:38:00Z (2026-12-18 01:38 Vietnam). [Stable 2.1.3](https://github.com/olivergiangvu/aiostreams-alfred-addon/releases/tag/v2.1.3).

- Frozen source: `0c5384d77afbe84225467fb7ce76a5662384ef87`
- [Development](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/50123206040)
- [Candidate](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/50126555831), attempt 1, artifact 17149053898
- [Promotion](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/50128308843), attempt 1
- Approval commit: `5edfadc00f7c88a725ba07c86d603e69dd47acaf`
- Archive SHA256: `74375e6c445d940627a871bb6a98290b0c7c550ccfabbe9a00e653bcd95aa030`
- Installer SHA256: `842f75852d7f479f11483ce6a2aae78843f7e90d8b57e2229607f2b2bb30abd0`

### Verified public asset digests

| Asset | SHA256 |
| --- | --- |
| AIOStreams-Addon-2.1.3.alfredworkflow | `842f75852d7f479f11483ce6a2aae78843f7e90d8b57e2229607f2b2bb30abd0` |
| BUILD-INFO.txt | `1f0572ba434b1412e4dae857762c421b521528281ff9cb6ae2b43eee5afe1c13` |
| RELEASE-NOTES.md | `f9365b493588fbd15582e4ae37e6ac8f305ec6c094ee8837434b8f1492c442cc` |
| SHA256SUMS.txt | `6e6b332bf8744f5c58a17298921a6cbb1ae95eb903ae9dd57646b2bc31913c99` |
| THIRD-PARTY-NOTICES.md | `c814f0b9b9edf10bf2fe23be320b24d581811fbd7497985d5bb9ff911ddebd97` |

Promotion validated actual archive bytes and every uploaded asset digest against the extracted immutable candidate. Public release API confirms all five uploaded assets and the approved installer digest. No asset replacement or rebuild. Published release notes remain identical to the candidate artifact. Tag and release branch remain immutable; main may receive documentation-only follow-ups.

[Approval](release-approvals/2.1.3.json) · [QA](QA-2.1.3.md) · [Release process](RELEASE-PROCESS.md) · [2.1.2 record](history/RELEASE-CHECKLIST-2.1.2.md)
