# F001 — Khung plugin · PRD

> Nháp (chờ repo `shiba-ai-nvim` và duyệt). Thuộc v0.1 của `docs/prds/prd-shiba-ai-nvim-2026-12-19/prd.md`; kiến trúc: `docs/architecture/shiba-ai-nvim.md`.

## Làm gì, vì sao
Dựng khung để các feature sau (Provider, Chat, Diff, Mockup, Cổng) cắm vào mà không đổi nền: runner test headless, lớp chạy tiến trình, kho trạng thái `.shiba/`, cấu hình và phím, i18n `vi`, `:checkhealth shiba`, và spike S-2 (parser HTML).

## Trong phạm vi
- Test runner headless không phụ thuộc plugin ngoài (`make test`).
- `proc.run()` bọc `vim.system` (timeout, kill, stdin, bản giả cho test).
- `store/fsio` + `store/state`: ghi nguyên tử, `schema_version`, validate.
- `config`/`keymaps`/`init.setup`/`plugin/shiba.lua`: tiền tố `<leader>S`, phím cấu hình được.
- `i18n` (`vi` đủ khoá nền, `en` rỗng rơi về khoá).
- `:checkhealth shiba` (Neovim ≥ 0.10, `claude`, `mockup-studio`, `git`, `docs/` có git theo dõi) — chốt S-3.
- Spike S-2: chọn parser HTML cho `sanitize`.

## Ngoài phạm vi
Provider, Chat, Diff, Studio, cổng duyệt, harness (các feature sau).

## Nghiệm thu
| AC | Tiêu chí | PRD |
|---|---|---|
| A1 | `make test` chạy headless, thất bại khi test đỏ, không tải gì từ mạng | NFR-3 |
| A2 | `proc.run` chạy lệnh bất đồng bộ, hết giờ trả mã 124, `kill` dừng được, bản giả phát lại đầu ra | NFR-1, FR-31 |
| A3 | `state` ghi nguyên tử; file sai schema/hỏng bị từ chối với lỗi có khoá i18n | §4.0.3 |
| A4 | `setup(opts)` áp mặc định `<leader>S`; phím ghi đè được; không phím đơn toàn cục | FR-30 |
| A5 | `i18n.t` trả chuỗi `vi`; khoá thiếu rơi về `en` rồi khoá thô không crash | FR-27 |
| A6 | `:checkhealth shiba` báo đúng thiếu/đủ từng phụ thuộc và phiên bản Neovim | FR-29 |
| A7 | Báo cáo S-2 chọn parser kèm fixture HTML (Tailwind CDN, `on*`, `<script>`) | §4.0.2 |
