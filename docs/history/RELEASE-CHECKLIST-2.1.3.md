# Release verification — Stable 2.1.3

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

## Verified public asset digests

| Asset | SHA256 |
| --- | --- |
| AIOStreams-Addon-2.1.3.alfredworkflow | `842f75852d7f479f11483ce6a2aae78843f7e90d8b57e2229607f2b2bb30abd0` |
| BUILD-INFO.txt | `1f0572ba434b1412e4dae857762c421b521528281ff9cb6ae2b43eee5afe1c13` |
| RELEASE-NOTES.md | `f9365b493588fbd15582e4ae37e6ac8f305ec6c094ee8837434b8f1492c442cc` |
| SHA256SUMS.txt | `6e6b332bf8744f5c58a17298921a6cbb1ae95eb903ae9dd57646b2bc31913c99` |
| THIRD-PARTY-NOTICES.md | `c814f0b9b9edf10bf2fe23be320b24d581811fbd7497985d5bb9ff911ddebd97` |

Promotion validated actual archive bytes and every uploaded asset digest against the extracted immutable candidate. Public release API confirms all five uploaded assets and the approved installer digest. No asset replacement or rebuild. Published release notes remain identical to the candidate artifact. Tag and release branch remain immutable; main may receive documentation-only follow-ups.

[Approval](../release-approvals/2.1.3.json) · [QA](../QA-2.1.3.md) · [Release process](../RELEASE-PROCESS.md) · [2.1.2 record](RELEASE-CHECKLIST-2.1.2.md)
