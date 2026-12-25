const fs = require('node:fs');
const path = require('node:path');
const xlsx = require('xlsx');
const dir = path.join(process.argv[2], 'assets/documents');
for (const [file, value] of [['prior', 12], ['current', 39], ['private', 27], ['library', 11]]) {
  const book = xlsx.utils.book_new();
  xlsx.utils.book_append_sheet(book, xlsx.utils.aoa_to_sheet([
    ['Nội dung mẫu', 'Số lượng'], ['Đăng ký mới', value], ['Duy trì', 9],
  ]), 'Tổng hợp');
  xlsx.utils.book_append_sheet(book, xlsx.utils.aoa_to_sheet([['Chi tiết', 'Sản phẩm']]), 'Chi tiết');
  xlsx.writeFile(book, path.join(dir, file+'.xlsx'));
}
// One-page ASCII PDF used only for byte equality checks and content type.
const stream = 'BT /F1 14 Tf 30 700 Td (Sample document) Tj ET';
let pdf = '%PDF-1.4\n';
const offsets = [];
for (const item of [
  '<< /Type /Catalog /Pages 2 0 R >>',
  '<< /Type /Pages /Count 1 /Kids [3 0 R] >>',
  '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>',
  '<< /Length '+stream.length+' >>\nstream\n'+stream+'\nendstream',
  '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
]) {
  offsets.push(pdf.length);
  pdf += offsets.length+' 0 obj\n'+item+'\nendobj\n';
}
const start = pdf.length;
pdf += 'xref\n0 6\n0000000000 65535 f \n';
for (const n of offsets) pdf += String(n).padStart(10, '0') + ' 00000 n \n';
pdf += 'trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n'+start+'\n%%EOF\n';
fs.writeFileSync(path.join(dir, 'guide.pdf'), pdf);
