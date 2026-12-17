# Branch closeout — Stable 2.1.0

Audit against main 821c71eec13787904ecc8af5b314cb0cdfd72e88, 2026-12-17. No open PRs at inspection time. 34 branch tips are ancestors of main; two promotion branches have one unique approval commit each. Preserve these exact commits with archive tags before deleting the branches. All public release tags and assets stay unchanged. The legacy branch is already reachable via main (commit ee30753aba8b6178c6df8f9c176f2ec4f31aebf6).

Run `bash scripts/retire-2.1.0-branches.sh --dry-run`, then `--apply` from the owner's authenticated local clone. The script uses explicit audited SHAs, merge ancestry checks, open-PR check, and one atomic push with leases. It does not delete newer/unreviewed branches. Local unmerged branches are retained unless their exact promotion commit is archived. Old promotion workflow reruns are no longer intended after branch retirement.

| Branch | Audited tip | Disposition |
| --- | --- | --- |
| archive/pre-rc2-legacy | `ee30753aba8b6178c6df8f9c176f2ec4f31aebf6` | Retire (ancestor of main) |
| develop | `e50243341f5982a1ec053bee6ff049b166241887` | Retire (ancestor of main) |
| development-2.0 | `5a80f0f8bbea2d98d7a2caec7a3c5fc5fc1b44a3` | Retire (ancestor of main) |
| development-2.1 | `389ee85a38f9c493890bf9252728b9dc3781c21c` | Retire (ancestor of main) |
| feature/beta-0.1.0-cleanup | `f38df9cb14ed7ad5e59d13c1b876333800a9d24a` | Retire (ancestor of main) |
| feature/beta-0.1.0-favorites | `63a1cb9ea9310ad5ac84b82f2e6b70b78bded5b4` | Retire (ancestor of main) |
| feature/beta-0.1.0-navigation | `005029aa3472d67047aefcdc745750402b15a2c9` | Retire (ancestor of main) |
| feature/beta-0.1.0-onboarding | `5564e2914957f5b2e1a4b5b656629c005d45d4e7` | Retire (ancestor of main) |
| feature/beta-0.1.0-performance | `8e34fca054df95f4db88d3f2cae97142339d13c4` | Retire (ancestor of main) |
| feature/beta-0.1.0 | `efc905f7aba808c066935298298efc73e32c2c0f` | Retire (ancestor of main) |
| feature/jellyfin-foundation | `a0f3d5009c289ff7e6b6b89bf19598ec5eddefcc` | Retire (ancestor of main) |
| feature/preview-3.21-ux | `736747912f29affac430adcb2668d29f5fd7c0dc` | Retire (ancestor of main) |
| feature/preview-3.22-navigation | `48f5449838d10815e1179c822882327c55fc5c11` | Retire (ancestor of main) |
| feature/preview-3.23-performance | `febd665683ae09b436fd132fdfaef05678ac0047` | Retire (ancestor of main) |
| feature/preview-3.23.1-source-filter | `06731c8345c8995a4d7e51e8aa7ea6360299aa1d` | Retire (ancestor of main) |
| feature/preview-3.24-hardening | `99ae9208a122d2f2b143b8ace044f6a371ab96ab` | Retire (ancestor of main) |
| hotfix/2.0.1 | `0c10348c16b8306a1f1beac869432b374399ef83` | Retire (ancestor of main) |
| hotfix/2.0.2 | `2118722d54cdb4d2989d86eed97c2c1376a26103` | Retire (ancestor of main) |
| hotfix/2.0.3 | `eade3c4349b02420b8d6bce92aea51b33359c906` | Retire (ancestor of main) |
| hotfix/2.0.4 | `834515bd155a1f7026eb6d04db718caa153c5199` | Retire (ancestor of main) |
| promote/2.0.4 | `500b794249249252c9f50b40429999a6ce243933` | Archive tag archive/promote-2.0.4 then retire |
| promote/2.1.0 | `a713e6738effaab95f81ecb363359c082a74d818` | Archive tag archive/promote-2.1.0 then retire |
| release/0.1.0-rc.1 | `4dd02061b4769e58c261b14c9791858944333e35` | Retire (ancestor of main) |
| release/0.1.0-rc.1.1 | `32e3cd06b7efcf27a4a867a4084cce7af092a02b` | Retire (ancestor of main) |
| release/0.1.0-rc.1.2 | `f63720c30e70df0a800fd026d4bfe759c9bc2b27` | Retire (ancestor of main) |
| release/0.1.0-rc.1.3 | `ee30753aba8b6178c6df8f9c176f2ec4f31aebf6` | Retire (ancestor of main) |
| release/0.1.0-rc.2 | `8c6c2867f775da856afb34233643acb3eec85395` | Retire (ancestor of main) |
| release/0.1.0 | `b8b279d68a98de31d94140cb889cc516ddbdffca` | Retire (ancestor of main) |
| release/0.1.1 | `82939eba97c7e141cdde1d9584da3204efe31866` | Retire (ancestor of main) |
| release/0.1.2 | `5f8031af0431bcff581173a8de6e8dba5b4de84c` | Retire (ancestor of main) |
| release/2.0.0 | `cb883cf49e13cecc0ce1a3d39f33384898528fe3` | Retire (ancestor of main) |
| release/2.0.1 | `a5c299fa89f43439a452e76dbbd6f493ac077af0` | Retire (ancestor of main) |
| release/2.0.2 | `5ab5249634b4a804488c148a248b0c1397420a8a` | Retire (ancestor of main) |
| release/2.0.3 | `27745e0347e901eebd2c70d405157d25432ced6a` | Retire (ancestor of main) |
| release/2.0.4 | `88f2f179791b1486c70973a1ed737d877adfd09f` | Retire (ancestor of main) |
| release/2.1.0 | `7f87e2da6232b1106f217f71a6dfe19892e5c4b5` | Retire (ancestor of main) |

Execution status: script prepared; remote deletion requires authenticated Git CLI because the connected GitHub interface has no branch deletion action.
