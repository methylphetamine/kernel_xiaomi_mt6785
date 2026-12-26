# Pox perfmgr controls (MT6785 / begonia)

Runtime controls exposed by `drivers/misc/mediatek/performance/pox_control.c`
(requires `CONFIG_POX_MANAGER_ACCESS=y`, merged into every variant from
`arch/arm64/configs/pox_core.config`).

## New proc / sysfs nodes

| Interface | Mode | Values |
| --- | --- | --- |
| `/proc/perfmgr/dc_dimming` | 0644 | `on`/`off`/`enable`/`disable`/`0`/`1`; scales the LM36273 normal current DAC to 55% (no PWM). HBM paths are unchanged. |
| `/sys/kernel/dc_dimming` | 0644 | `0` or `1`. |
| `/proc/perfmgr/thermal_profile` | 0644 | `0` stock (1000 m°C/s), `1` cool (700), `2` balanced (1200), `3` performance (1800), `4` extreme (2400, enables thermal-off under `CONFIG_POX_OVERCLOCK`). |
| `/sys/kernel/thermal_profile` | 0644 | Same integer values. |
| `/proc/perfmgr/zram_tuning` | 0644 | Read: `algorithm=`, `available=`, `state=`. Write a compressor name (`lz4`, `lz4hc`, `zstd`, `842`) or `key=name`. Only accepted while zram0 is not initialised; later writes return `-EBUSY` and are rejected. |
| `/proc/perfmgr/wakelock_stats` | 0444 | Wakeup source table matching `/sys/kernel/debug/wakeup_sources`, readable without `CONFIG_DEBUG_FS`. |

The `pox_config` proc/sysfs interface gained `dc_dim=`, `thermal_profile=` and
`zram_comp=` keys; all three are accepted by `pox_manager_key_allowed()` and by
`/proc/perfmgr/pox_config`. `/proc/perfmgr/profile` also reports
`dc_dim:` and `thermal_profile:`.

## Network defaults

`arch/arm64/configs/pox_core.config` now sets:

- `CONFIG_DEFAULT_BBR=y` and `CONFIG_DEFAULT_TCP_CONG="bbr"`
- `CONFIG_NET_SCH_FQ=y` and `CONFIG_NET_SCH_FQ_CODEL=y`
- `CONFIG_SECURITYFS=y`

`droidspaces.config` adds `CONFIG_NF_NAT_MASQUERADE_IPV6=y`. The boot rc in
`build.sh` already writes `fq` to `default_qdisc` and `bbr` to
`tcp_congestion_control`.

## CI validation

`.github/workflows/pox-build.yml` runs `scripts/check-pox-config.sh` in a
standalone `config-check` job before `matrix-prep`/build jobs. It verifies that
every fragment exists and is merged by `build.sh`, that every `CONFIG_*`
fragment symbol has a Kconfig definition and no fragment assigns conflicting
values, that the critical symbols stay `=y`, that `build.sh` parses and keeps
its BBR/fq boot defaults, and that workflow root variants map to patch files.
