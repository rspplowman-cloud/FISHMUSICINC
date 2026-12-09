# Infrastructure

The live systems behind FISHMUSICINC.

[← Back to README](../README.md)

---

| Resource | Details |
|---|---|
| **Domain** | [fishmusicinc.com](https://fishmusicinc.com) |
| **Edge Worker** | `fishmusicinc-landing` — Cloudflare Edge, global |
| **Cloudflare Zone** | Active — marek/tara nameservers, Free plan |
| **Database** | `fishmusicinc-db` — Cloudflare D1 (ID: `6d568a02-7301-45ad-8254-33cfe09ae1ea`) |
| **KV Workers** | `fish-noizy-ai` — `KV_ROYALTIES`, `KV_SESSIONS` |
| **Security** | DMARC ✅ · SPF ✅ · DNSSEC pending · AI Bots blocked |
| **Email** | rsp@fishmusicinc.com → Cloudflare Email Routing → rsp@noizy.ai |
| **Consent Kernel** | HEAVEN Worker — all license events on immutable ledger |

## Open items

| Item | Status |
|---|---|
| DNSSEC | Pending |
| Email forward | Bounced in Jun 2026; being rebuilt |
