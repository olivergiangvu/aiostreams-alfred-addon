# Release verification — 2.1.3 RC1

- [x] Beta.4 owner acceptance 18/18 (12 core, 6 regression).
- [x] macOS development CI [50123206040](https://github.com/olivergiangvu/aiostreams-alfred-addon/actions/runs/50123206040) success, source `047ab433bcd92f79f13fbed8edef05ecd15d5117`.
- [x] Freeze version metadata and documentation only.
- [ ] Successful final candidate CI; record exact source SHA, run ID, artifact ID, archive digest and installer SHA256.
- [ ] Owner installs exact candidate artifact and explicitly approves Stable.
- [ ] No-rebuild promotion; verify all five assets, tag, Latest and main.
- [ ] Independent clean-machine and Intel runtime certification.

Production remains 2.1.2 until explicit promotion. [Previous release record](history/RELEASE-CHECKLIST-2.1.2.md) · [QA](QA-2.1.3.md) · [Release process](RELEASE-PROCESS.md).
