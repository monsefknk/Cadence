# Cadence ⏱ — cron expressions, explained

[![CI](https://github.com/monsefknk/Cadence/actions/workflows/ci.yml/badge.svg)](https://github.com/monsefknk/Cadence/actions/workflows/ci.yml)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
![macOS & Linux](https://img.shields.io/badge/platform-macOS%20%7C%20Linux-lightgrey)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

Paste a cron line, find out what it really does and when it will run next.

```console
$ cadence "*/15 9-17 * * 1-5" --count 4 --time-zone Europe/Paris
Every 15 minutes, 09:00–17:59, Monday through Friday
  Wed 16 Dec 2026  15:00  in 11 minutes
  Wed 16 Dec 2026  15:15  in 26 minutes
  Wed 16 Dec 2026  15:30  in 41 minutes
  Wed 16 Dec 2026  15:45  in 56 minutes

$ cadence "0 0 13 * 5" -c 3
At 00:00, on day 13 of the month or on Friday
  Fri 18 Dec 2026  00:00  in 1 day
  Fri 25 Dec 2026  00:00  in 1 week
  Fri 1 Jan 2027  00:00  in 2 weeks

$ cadence "61 * * * *"
cadence: 61 is out of range for minute (0–59)
```

That second example is the classic cron trap: when **both** day fields are set, a day matches if
*either* does. It isn't only "Friday the 13th". Cadence says so in plain words.

## Supports

- Lists `1,15`, ranges `9-17`, steps `*/15` and `9-17/2`, names `jan-mar`, `mon-fri`, Sunday as `0` or `7`
- Macros: `@yearly`, `@monthly`, `@weekly`, `@daily`, `@hourly`
- Time zones (`--time-zone`), leap days, month lengths, year rollover
- Errors that say what's wrong and where

## CadenceCore

`Cron` parses into five fields of allowed values. `next(_:after:calendar:)` skips whole months, days and
hours that can't match instead of ticking minute by minute. A test checks it against a brute-force
minute-by-minute walk for several expressions over 40 days.

```bash
swift test
swift run cadence "@weekly"
```

## License

MIT — see [LICENSE](LICENSE).
