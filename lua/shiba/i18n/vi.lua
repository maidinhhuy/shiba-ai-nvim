return {
  -- Bước (Glossary PRD §3)
  ["step.mockup"] = "Mockup",
  ["step.prd"] = "PRD",
  ["step.design"] = "design",
  ["step.tasks"] = "tasks",
  ["step.harness"] = "harness",
  ["step.acceptance"] = "nghiệm thu",

  -- Trạng thái
  ["status.pending"] = "chờ",
  ["status.working"] = "đang làm",
  ["status.awaiting_approval"] = "chờ duyệt",
  ["status.approved"] = "đã duyệt",
  ["status.stale"] = "lệch",

  -- Lỗi
  ["error.proc.spawn"] = "Không chạy được tiến trình: %s",
  ["error.state.schema"] = "Kho trạng thái không đúng lược đồ: %s",
  ["error.studio.down"] = "Không kết nối được Mockup Studio",
  ["error.provider.missing"] = "Không tìm thấy Provider: %s",

  -- Health
  ["health.nvim.ok"] = "Neovim %s",
  ["health.nvim.old"] = "Neovim %s quá cũ, cần >= 0.10",
  ["health.studio.ok"] = "Đã tìm thấy mockup-studio",
  ["health.studio.missing"] = "Không tìm thấy mockup-studio",
  ["health.provider.ok"] = "Đã tìm thấy Provider: %s",
  ["health.provider.missing"] = "Không tìm thấy Provider: %s",

  -- Nhãn xác nhận
  ["prompt.yn"] = "[y/N]",
  ["prompt.confirm"] = "%s [y/N]",
}
