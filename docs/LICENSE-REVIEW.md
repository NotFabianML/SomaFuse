# License and attribution review

The noncommercial requirement takes priority. Original SomaFuse material uses [PolyForm Noncommercial 1.0.0](../LICENSE.md), from the [publisher](https://polyformproject.org/licenses/noncommercial/1.0.0/). Read its permitted purposes, institutional provisions and distribution notices. This is [source-available](https://opensource.org/faq), outside the OSI open-source definition. Do not assume the terms prohibit independent implementations or supersede upstream grants.

| Source | Decision |
|---|---|
| [MyOhm](https://github.com/santifs/myohm/blob/main/LICENSE.md) | Component-specific. Original mobile and tools software uses Apache 2.0. Review each file, third-party exclusions, notices and modification records before reuse. Hardware and bench data have separate terms. |
| [openScale](https://github.com/oliexdev/openScale) | GPL v3 project. Consult for interoperability. Keep GPL implementation code out of this noncommercial distribution absent separate permission. |
| [GRDB](https://github.com/groue/GRDB.swift) | MIT, Copyright (C) 2015-2025 Gwendal Roué. Pinned exactly to [v7.12.1](https://github.com/groue/GRDB.swift/releases/tag/v7.12.1), revision `ba709ef3c4976c5bde0eea7e997d6a7e31ac1c8d`, recorded in `Packages/Storage/Package.resolved`. The manifest declares no default external dependencies. The notice is kept in [Packages/Storage/Notices](../Packages/Storage/Notices/GRDB-LICENSE.txt) and the iOS app target copies it into the app bundle. Include it with any other binary distribution. Only `Packages/Storage` depends on it, with no modifications. Review any version bump before changing the pin. |
| [lolouk44/xiaomi_mi_scale](https://github.com/lolouk44/xiaomi_mi_scale) | MIT, Copyright (c) 2020 lolouk44. Community reverse-engineered Mi Fit / Zepp body metric formulas, reimplemented in Swift and Python for the stock-app compatible tier. No upstream code is copied. Parity fixtures hold values produced by the upstream code on synthetic inputs. The notice is kept in [Packages/Science/Registry/Notices](../Packages/Science/Registry/Notices/xiaomi_mi_scale-LICENSE.txt). Include it with any binary distribution. |
| [GitHub Spec Kit v1.5.1](https://github.com/github/spec-kit/tree/v1.5.1) | Built-in Codex and Claude integration files and shared templates/scripts. MIT license and copyright are preserved in [the notice](../.specify/LICENSE). |
| Publications, design tools and device documentation | Cite methods. Review rights before importing code, data, artwork or full texts. |

No upstream app code is included in this planning commit. Track origin, revision, owner, license, changes and required notices for future imports. Review contributor rights, distribution terms and App Store compatibility before releasing binaries.
