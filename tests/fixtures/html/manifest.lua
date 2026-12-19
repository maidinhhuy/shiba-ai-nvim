-- Kỳ vọng cho từng fixture HTML của spike S-2 (sanitize).
-- `absent`: chuỗi (không phân biệt hoa/thường, plain) KHÔNG được còn trong đầu ra.
-- `present`: chuỗi (phân biệt hoa/thường, plain) PHẢI còn trong đầu ra.
local CDN = '<script src="https://cdn.tailwindcss.com"></script>'
return {
  ['valid-tailwind.html'] = {
    present = { CDN, 'data-goto="home"', 'class="bg-blue-600', '<title>Đăng nhập</title>' },
    absent = {},
  },
  ['onclick.html'] = {
    present = { CDN, 'data-goto="home"', 'class="bg-blue-600 text-white"', 'class="underline"', 'src="x.png"' },
    absent = { 'onclick', 'onmouseover', 'onerror', 'alert(', 'steal(' },
  },
  ['inline-script.html'] = {
    present = { CDN, '<p>Xin chào</p>', '<p>Cuối</p>' },
    absent = { 'pwned', 'evil.example', 'document.cookie', 'var x', 'text/javascript' },
  },
  ['uppercase-script.html'] = {
    present = { CDN, '<p>An toàn</p>' },
    absent = { "alert('", 'upper', 'mixed', 'newline' },
  },
  ['uppercase-on-attr.html'] = {
    present = { CDN, 'data-goto="home"', 'data-onclick-note', 'class="ok"' },
    absent = { 'alert(1)', 'a()', 'b()', 'c()', 'onfocus', 'onerror' },
  },
  ['javascript-href.html'] = {
    present = { CDN, 'href="https://example.com/ok"', 'href="#section"', 'data-goto="home"' },
    absent = { 'javascript', 'alert(', 'data:text/html' },
  },
  ['nested-unclosed.html'] = {
    present = { CDN, 'Đoạn một', 'Đoạn hai không đóng', 'chồng chéo', 'data-goto="next"' },
    absent = { 'onclick', 'evil()', 'x()' },
  },
  ['data-goto.html'] = {
    present = { CDN, 'data-goto="home"', "data-goto='settings'", 'data-goto=profile' },
    absent = { 'onclick', 'go()' },
  },
  ['script-close-in-attr.html'] = {
    -- `</script>` trong giá trị thuộc tính là dữ liệu, không phải thẻ: thuộc tính
    -- `title`/`data-x` phải còn nguyên; `onclick` (và alert(2)) phải mất.
    present = { CDN, '<p>Đoạn an toàn</p>', 'class="card"', 'title="</script><script>alert(1)</script>"', "data-x='</script>'" },
    absent = { 'onclick', 'alert(2)' },
  },
}
