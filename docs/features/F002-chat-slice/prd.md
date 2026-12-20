# F002 — Chat dùng được (lát dọc) · PRD

> Nháp, chờ Huy duyệt. Thuộc v0.1 của `docs/PRD.md`; kiến trúc: `docs/ARCHITECTURE.md`. Thay đổi thứ tự so với kế hoạch cũ (Provider → parser → Chat → …): gộp thành **một lát dọc** để có thứ dùng được sớm (quyết định của Huy, 2026-12-20).

## Làm gì, vì sao
Sau F002, Huy mở Neovim, gõ `<leader>Sc` (hoặc `:Shiba chat`), gõ câu hỏi ở ô nhập, bấm `<CR>` (Normal) và thấy `claude` trả lời **stream** vào log. `<C-c>` dừng, lịch sử còn sau khi tắt Neovim, `<leader>Sr` chạy lại. Nếu AI trả khối đề xuất (`diff`, `new-file`) thì log hiện dòng `[chờ duyệt] sửa N file (+a −b)`. Chưa duyệt hay áp được gì: Diff view là feature sau, nên Provider vẫn không-ghi (NFR-4).

## Trong phạm vi (FR)
- **FR-8** Chat gồm log nomodifiable + ô nhập; gửi bằng `<CR>` ở Normal của ô nhập.
- **FR-9** `<C-c>` dừng (giữ phần đã stream), timeout cấu hình, `<leader>Sr` chạy lại lượt cuối; lỗi auth/giới hạn tốc độ hiện nguyên nhân, không retry âm thầm.
- **FR-10** (phần chạy được) `]u`/`[u` nhảy lượt; `<CR>` trên dòng Đề xuất báo "Diff chưa có ở bản này".
- **FR-11** Lịch sử lưu `.shiba/chat/F000/` và phục hồi khi mở lại; lượt lỗi/dừng được đánh dấu.
- **FR-12** Dòng Đề xuất `[chờ duyệt]` (chỉ hiển thị) hoặc `[bị từ chối] <lý do>` khi khối không đóng / đường dẫn ngoài allow-list.
- **FR-31** Lớp Provider `claude` không-ghi theo S-1; thiếu CLI → một dòng thông báo, không crash.
- Ngữ cảnh: người dùng gõ `@đường/dẫn` trong tin nhắn để đính kèm file; áp danh sách chặn (`.env*`, `*.pem`, `*.key`, `id_rsa*`…) **trước** khi gửi; lịch sử vài lượt gần nhất được đưa vào prompt (Provider không có phiên).
- Phím: `<leader>Sc` mở, `<leader>Sq` đóng, `<leader>Sr` chạy lại.

## Giả định đã chốt (ghi để Huy bác nếu sai)
1. Chưa có Feature nào (đó là việc của feature sau) nên Chat gắn vào Feature giả **`F000`** ("chat tự do"). Khi có Feature thật, truyền id thật vào cùng API.
2. Chỉ một Chat mở một lúc trong mỗi tab; mở lại thì dùng lại buffer.
3. `mockup-op` được parser nhận diện nhưng **chưa validate/hiển thị** (thuộc feature Mockup).
4. Mỗi lần gửi là một lệnh `claude -p` mới tốn token thật của Huy; **mọi test tự động dùng Provider giả**, không gọi LLM.

## Ngoài phạm vi
Diff view và duyệt/áp (F-Diff), tạo Feature, Cổng/trạng thái, Mockup Studio, sinh PRD/design, harness, Picker, `@selection/@diagnostic`, hiển thị `en` đầy đủ (khoá `en` có sẵn nhưng chưa dịch kỹ).

## Nghiệm thu
| AC | Tiêu chí | PRD |
|---|---|---|
| B1 | `providers/claude.build_cmd` đúng cờ S-1; `parse_stream_line` phát lại fixture S-1 ra đúng văn bản và một sự kiện `done` ok | FR-31 |
| B2 | Dòng hỏng bị bỏ qua không ném; `result.is_error` và `rate_limit` khác `allowed` thành sự kiện lỗi có nguyên nhân | FR-9 |
| B3 | `proposal.parser` tách đúng khối từ văn bản fixture; khối không đóng → loại cả lượt; đếm `+a −b` đúng | FR-12 |
| B4 | `proposal.validate` loại `..`, đường dẫn tuyệt đối, `.git/`, `.shiba/`, symlink thoát repo | NFR-4 |
| B5 | `context.build` chặn file nhạy cảm, mở rộng `@path`, cắt theo giới hạn, có hướng dẫn giao thức đề xuất và lịch sử | FR-31 |
| B6 | `providers.run_turn` stream đúng thứ tự, `kill` → `stopped`, hết giờ → `timeout`, thiếu CLI → `missing`, stdin không bị treo | FR-9 |
| B7 | `chat.history` lưu/đọc vòng tròn đúng thứ tự, giữ trạng thái lượt lỗi, bỏ qua file hỏng | FR-11 |
| B8 | `chat.buffers`: log nomodifiable, phím đơn chỉ buffer-local, `append_stream` không cướp con trỏ khi đã cuộn | FR-8, NFR-2 |
| B9 | `chat.session`: gửi → log + lưu; `stop` giữ phần đã stream; `rerun`; mở lại phục hồi; từ chối gửi khi đang bận; dòng Đề xuất | FR-8–FR-12 |
| B10 | `:Shiba chat`, `<leader>Sc/Sq/Sr` chạy trọn một lượt bằng Provider giả trong nvim headless | FR-30 |
| B11 | **Huy tự dùng** trên máy thật với `claude` thật (kịch bản ở `tasks.md`) | AC-9 (phần v0.1) |
