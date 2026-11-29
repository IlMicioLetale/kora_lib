- 0.3.0
  - test

- 0.3.1
  - added bridge modules
  - added version check modules

  
- 0.3.2
  - moved the QB UI shims (qb-menu, qb-input, qb-radialmenu, qb-minigames, progressbar) to `modules/bridge/compat/qb/ui`
  - one shared `Kora.compat.provideExport` implementation (`modules/bridge/compat/shared/provide_export.lua`)
  - qb-menu caches icon lookups, qb-radialmenu recovers from a failed wheel, progressbar no longer replicates `inv_busy`
  - `screenshot-basic` export aliases now live in the screenshot module
