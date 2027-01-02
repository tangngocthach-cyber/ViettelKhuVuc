'use strict';
// Run only inside the loopback test server created by test.sh. No production
// accounts, URLs, credentials, datasets or external assets are used.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const port = Number(process.argv[2]);
const root = process.argv[3];
assert(Number.isInteger(port) && port > 0 && port <= 65535);
const host = 'http://127.0.0.1:' + port;
const docs = path.join(root, 'assets/documents');
const routes = {
  library: '/e-tai-lieu.php',
  reader: '/tai-lieu-xem.php?id=1&file=11',
  verify: '/xac-thuc-chung-chi.php?code=TEST-002',
  sales: '/kho-du-lieu-excel.php',
  courses: '/khoa-hoc.php',
  lesson: '/khoa-hoc-chi-tiet.php?id=1',
  certificates: '/chung-chi-cua-toi.php',
  history: '/lich-su-hoc-tap.php',
  tools: '/tien-ich-noi-bo.php',
};
if (fs.existsSync(path.join(root, 'e-hoc.php'))) routes.exams = '/e-hoc.php';
const failures = [];
let passed = 0;
async function check(title, task) {
  try {
    await task();
    console.log('PASS', title);
    passed++;
  } catch (error) {
    console.error('FAIL', title, error);
    failures.push(title);
  }
}

async function request(route, role = 'staff', disabled = '') {
  const result = await fetch(host + route, {
    redirect: 'manual', signal: AbortSignal.timeout(7000),
    headers: {'X-QA-Role': role, 'X-QA-Disabled': disabled},
  });
  const bytes = Buffer.from(await result.arrayBuffer());
  return {status: result.status, bytes, text: bytes.toString('utf8'), headers: result.headers};
}

async function verifyAccess() {
  await check('Phân quyền tài liệu công khai và nội bộ', async () => {
    for (const role of ['guest', 'restricted', 'staff']) {
      const {status, text} = await request(routes.library, role);
      assert.equal(status, 200);
      assert.match(text, /Cẩm nang tư vấn dịch vụ/);
      assert.doesNotMatch(text, /QA_DOCUMENT_DISABLED/);
      assert.equal(text.includes('Quy trình nội bộ'), role === 'staff');
      if (role !== 'staff') {
        assert.doesNotMatch(text, /Nội bộ\.xlsx|file=21|kho-du-lieu-excel\.php|tien-ich-noi-bo\.php/);
      }
    }
  });
  await check('Tôn trọng đăng nhập, quyền kho dữ liệu và bật tắt phân hệ', async () => {
    for (const route of [routes.sales, routes.history, routes.certificates, routes.tools, routes.courses]) {
      const denied = await request(route, 'guest');
      assert.equal(denied.status, 302, route);
      assert.equal(denied.headers.get('location'), '/tai-khoan-dang-nhap.php');
    }
    for (const route of [routes.sales, routes.sales + '?raw=102', routes.tools]) {
      assert.equal((await request(route, 'restricted')).status, 403, route);
    }
    const off = await request(routes.library, 'staff', 'module_documents_enabled');
    assert.equal(off.status, 302);
    assert.equal(off.headers.get('location'), '/index.php');
  });
  await check('Không lộ bài làm hay chứng chỉ của tài khoản khác', async () => {
    const mine = await request(routes.certificates);
    assert.equal(mine.status, 200);
    assert.match(mine.text, /TEST-002/);
    assert.doesNotMatch(mine.text, /QA_OTHER_ACCOUNT/);
    const empty = await request(routes.certificates, 'empty');
    assert.match(empty.text, /Chưa có chứng chỉ/);
    assert.doesNotMatch(empty.text, /TEST-002/);
    const history = await request(routes.history);
    assert.match(history.text, /Cao nhất 4\/5/);
    assert.doesNotMatch(history.text, /response_id=103|response_id=104|QA_QUIZ_DISABLED/);
  });
  await check('Xác thực chứng chỉ công khai theo đúng mã', async () => {
    const valid = await request(routes.verify, 'guest');
    assert.equal(valid.status, 200);
    assert.match(valid.text, /Học viên thử nghiệm 01/);
    assert.doesNotMatch(valid.text, /Học viên thử nghiệm 02|QA_OTHER_ACCOUNT/);
    assert.match(valid.headers.get('cache-control') || '', /no-store/);
    const missing = await request('/xac-thuc-chung-chi.php?code=QA-UNKNOWN', 'guest');
    assert.match(missing.text, /Không tìm thấy chứng chỉ/);
    assert.doesNotMatch(missing.text, /Học viên thử nghiệm/);
  });
  await check('Bản ứng dụng cũ dùng phiên app, chỉ thu gọn thanh web khi nhúng', async () => {
    for (const route of [routes.sales, routes.certificates, routes.tools, routes.library]) {
      const legacy = await request(route, 'old-app');
      const web = await request(route);
      assert.match(legacy.text, /classList.add\('vm-page','vm-app'\)/);
      assert.doesNotMatch(web.text, /classList.add\('vm-page','vm-app'\)/);
    }
  });
  await check('Bộ lọc PHP khi tắt JavaScript', async () => {
    const library = await request(routes.library + '?q=bang+doi+chieu&type=excel');
    assert.match(library.text, /data-vf-count>1<\/strong>/);
    const sales = await request(routes.sales + '?month=6&year=2026&scope=revised');
    assert.match(sales.text, /data-vf-count>1<\/strong>/);
    assert.doesNotMatch(sales.text, /QA_SALES_DISABLED|QA_OLD_VERSION|prior\.xlsx/);
  });
  for (const [route, file, role] of [
    ['/excel-tai-xuong.php?id=1', 'current.xlsx','staff'],
    ['/kho-du-lieu-excel.php?raw=102', 'current.xlsx','staff'],
    ['/tai-lieu-tai-xuong.php?id=1&file=12','library.xlsx','staff'],
    ['/tai-lieu-tai-xuong.php?id=2&file=21','private.xlsx','staff'],
    ['/tai-lieu-tai-xuong.php?id=3','guide.pdf','guest'],
    ['/tai-lieu-xem.php?id=1&file=11&raw=1','guide.pdf','staff'],
    ['/tai-lieu-xem.php?raw=1-11','guide.pdf','guest'],
  ]) {
    await check('Đúng nội dung ' + route, async () => {
      const response = await request(route, role);
      assert.equal(response.status, 200);
      assert(response.bytes.equals(fs.readFileSync(path.join(docs, file))), 'File bytes do not match ' + file);
      if (route.includes('tai-xuong')) {
        assert.match(response.headers.get('content-disposition') || '', /attachment/i);
      }
    });
  }
  await check('Trang xem trước giữ mã tài liệu và tệp đã chọn', async () => {
    const preview = await request('/tai-lieu-xem.php?id=1&file=11&app=1');
    assert.equal(preview.status, 200);
    assert.match(preview.text, /data-qa-preview="\/tai-lieu-xem\.php\?raw=1-11"/);
    assert.match(preview.text, /tai-lieu-tai-xuong\.php\?id=1&amp;file=11/);
    assert.doesNotMatch(preview.text, /assets\/documents\/guide/);
  });
  await check('Phân biệt lượt xem, tải xuống và tải nội dung của trình xem', async () => {
    for (const [url, action] of [
      ['/tai-lieu-xem.php?id=1&file=11', 'view-1-11'],
      ['/tai-lieu-xem.php?raw=1-11', null],
      ['/tai-lieu-tai-xuong.php?id=1&file=12', 'download-1-12'],
      ['/tai-lieu-tai-xuong.php?id=1&file=21', null],
      ['/excel-tai-xuong.php?id=1', 'sales-1'],
      ['/kho-du-lieu-excel.php?raw=102', null],
    ]) {
      const result = await request(url);
      assert.equal(result.headers.get('x-qa-action'),action);
    }
  });
  await check('Kiểm tra HEAD và tải một phần đúng tệp PDF', async () => {
    const url = host + '/tai-lieu-xem.php?id=1&file=11&raw=1';
    const sample = fs.readFileSync(path.join(docs, 'guide.pdf'));
    const tags = {'X-QA-Role':'staff'};
    const head = await fetch(url, {method:'HEAD', headers:tags, redirect:'manual'});
    assert.equal(head.status, 200);
    assert.equal(Number(head.headers.get('content-length')), sample.length);
    assert.equal((await head.arrayBuffer()).byteLength, 0);
    const part = await fetch(url, {headers:{...tags, Range:'bytes=0-15'}, redirect:'manual'});
    assert.equal(part.status, 206);
    assert.equal(part.headers.get('content-range'), 'bytes 0-15/'+sample.length);
    assert(Buffer.from(await part.arrayBuffer()).equals(sample.subarray(0,16)));
    const past = await fetch(url, {headers:{...tags, Range:'bytes=9999999-'}, redirect:'manual'});
    assert.equal(past.status, 416);
    await past.arrayBuffer();
  });
  await check('Chặn tệp sai tài liệu, bản cũ, bản đã ẩn và tải khi chưa được phép', async () => {
    for (const [route, role] of [
      ['/tai-lieu-tai-xuong.php?id=1&file=21','staff'],
      ['/tai-lieu-tai-xuong.php?id=2&file=21','restricted'],
      ['/tai-lieu-xem.php?id=2&file=21&raw=1','guest'],
      ['/tai-lieu-tai-xuong.php?id=4','staff'],
      ['/kho-du-lieu-excel.php?raw=101','staff'],
      ['/kho-du-lieu-excel.php?raw=104','staff'],
      ['/excel-tai-xuong.php?id=1','restricted'],
      ['/excel-tai-xuong.php?id=3','staff'],
    ]) {
      const denied = await request(route, role);
      assert([302, 400, 401, 403, 404].includes(denied.status), route+' returned '+denied.status);
      assert(!denied.headers.has('content-disposition'), route);
    }
  });
}

async function runBrowser() {
  const browser = await chromium.launch({headless:true});
  try {
    const context = await browser.newContext({
      locale:'vi-VN', timezoneId:'Asia/Ho_Chi_Minh',
      extraHTTPHeaders:{'X-QA-Role':'staff'},
      reducedMotion:'reduce', serviceWorkers:'block',
    });
    await context.route('**/*', route => {
      const u = new URL(route.request().url());
      return u.origin === host ? route.continue() : route.abort();
    });
    const page = await context.newPage();
    page.setDefaultTimeout(5000);
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    page.on('response', response => {
      if (response.status() >= 400 && !response.url().includes('favicon.ico')) {
        errors.push(response.status() + ' ' + new URL(response.url()).pathname);
      }
    });
    const $ = selector => page.locator(selector);
    async function open(route, mode = '') {
      const url = new URL(route, host);
      if (mode) {
        url.searchParams.set('app', '1');
        url.searchParams.set('giao_dien', mode);
      }
      const response = await page.goto(url.href);
      assert.equal(response.status(), 200, route);
      await $('.vm-shell').waitFor({state:'visible'});
      await page.evaluate(() => document.fonts.ready);
    }

    for (const [label, width, height, mode] of [
      ['web', 1366, 910, ''], ['app', 390, 844, 'sang'], ['dark', 320, 640, 'toi'],
    ]) {
      await page.setViewportSize({width, height});
      for (const [key, route] of Object.entries(routes)) {
        await check(label + '/' + key, async () => {
          await open(route, mode);
          await page.screenshot({path:'build/web-preview/'+label+'-'+key+'.png', animations:'disabled'});
          if (mode) {
            assert.equal(await $('html').getAttribute('data-theme'), mode === 'toi' ? 'dark' : 'light');
            assert.equal(await $('#mainNavbar').isVisible(), false, 'Duplicate toolbar');
          }
          const overflow = await page.evaluate(() => document.documentElement.scrollWidth - innerWidth);
          assert(overflow <= 1, 'Horizontal overflow '+overflow+'px');
          assert.doesNotMatch(await $('body').innerText(), /QA_\w+_DISABLED/);
        });
      }
    }

    await page.setViewportSize({width:390,height:844});
    await check('Lọc nâng cao trên màn hình hẹp và giữ bộ lọc khi đổi kích cỡ', async () => {
      await open(routes.library, 'toi');
      const toggle = $('[data-vf-expand]');
      assert.equal(await $('#vf-detail').isVisible(), false);
      await toggle.click();
      await $('[name=type]').selectOption('excel');
      await toggle.click();
      assert.match(await toggle.innerText(), /1/);
      assert.equal(await $('#vf-detail').isVisible(), false);
      await page.setViewportSize({width:1060,height:760});
      await $('#vf-detail').waitFor({state:'visible'});
      assert.equal(await $('[name=type]').inputValue(), 'excel');
      await page.setViewportSize({width:390,height:844});
    });
    await check('Thư viện · tìm không dấu, mở tệp, trạng thái rỗng, xóa lọc', async () => {
      await open(routes.library, 'sang');
      await $('.vf-filter [name=q]').fill('bang doi chieu');
      await page.waitForFunction(() => document.querySelector('[data-vf-count]').textContent === '1');
      await $('article[data-id="1"] summary').click();
      const files = $('article[data-id="1"] .vf-part');
      assert.equal(await files.count(), 2);
      assert.match(await files.nth(1).locator('a.vf-primary').getAttribute('href'), /file=12/);
      const [download] = await Promise.all([
        page.waitForEvent('download'),
        files.nth(1).locator('a.vf-primary').click(),
      ]);
      const location = await download.path();
      assert(location && fs.readFileSync(location).equals(fs.readFileSync(path.join(docs, 'library.xlsx'))));
      await download.delete();
      await $('.vf-filter [name=q]').fill('no-match-qa');
      await $('.vf-empty').waitFor({state:'visible'});
      await $('.vf-empty [data-vf-reset]').click();
      assert.equal(await $('.vf-row:visible').count(), 3);
      assert.equal(new URL(page.url()).searchParams.get('app'), '1');
    });
    await check('Kho dữ liệu · lọc bản mới và xem Excel bằng SheetJS', async () => {
      await open(routes.sales, 'toi');
      await $('.vf-chips label:has(input[value=revised]) span').click();
      assert.equal(await $('.vf-row:visible').count(), 1);
      await $('.vf-row:visible a[href*="preview=102"]').click();
      await $('[data-vf-book] table tbody tr').first().waitFor();
      assert.match(await $('[data-vf-book] table').innerText(), /39/);
      await $('[data-vf-book] input').fill('dang ky');
      assert.equal(await $('[data-vf-book] tr:visible').count(), 1);
      await $('[data-vf-book] select').selectOption({label:'Chi tiết'});
      assert.match(await $('[data-vf-book] table').innerText(), /Sản phẩm/);
      await page.screenshot({path:'build/web-preview/app-workbook.png'});
    });
    await check('Khóa học · lọc tiến độ và học tiếp đúng bài', async () => {
      await open(routes.courses, 'sang');
      await $('[data-filter="ongoing"]').click();
      assert.equal(await $('[data-vl-item]:visible').count(), 1);
      await $('.vs-spot a').click();
      await $('#vl-lesson h2').waitFor();
      assert.equal(await $('#vl-lesson h2').textContent(), 'Xác định nhu cầu');
      await $('[data-vs-lookup] input[type=checkbox]').check();
      assert.equal(await $('[data-vs-done]:not([hidden])').count(), 1);
      // At mobile widths the lesson precedes its chapter list. The focus
      // toggle is intentionally offered only on the desktop split view.
      await page.setViewportSize({width:1366,height:910});
      await $('[data-vl-focus]').click();
      assert.equal(await $('[data-vl-focus]').getAttribute('aria-pressed'), 'true');
      await page.setViewportSize({width:390,height:844});
    });
    await check('Bài học · phục hồi nút sau khi chưa đủ điều kiện, không gửi lặp', async () => {
      await open(routes.lesson, 'sang');
      let attempts = 0;
      // Exercise the UI branch only. Never submit a quiz or call the production API.
      await page.route('**/hoan-thanh-bai-hoc.php', async route => {
        attempts++;
        await route.fulfill({status:200, json:{success:false, message:'Chưa đủ điều kiện hoàn thành.'}});
      });
      await $('.btn-complete-lesson').click();
      await page.waitForFunction(() => document.querySelector('[data-vs-feedback]').textContent.includes('Chưa đủ'));
      assert.equal(await $('.btn-complete-lesson').isEnabled(), true);
      assert.equal(attempts, 1);
    });
    await check('Chứng chỉ · lọc thời hạn và tìm theo mã', async () => {
      await open(routes.certificates);
      await $('[data-filter="soon"]').click();
      assert.equal(await $('[data-vl-item]:visible').count(), 1);
      assert.match(await $('[data-vl-item]:visible').innerText(), /TEST-002/);
      await $('[data-filter="expired"]').click();
      assert.match(await $('[data-vl-item]:visible').innerText(), /TEST-001/);
      await $('[data-filter="all"]').click();
      await $('[data-vl-filter] input').fill('test-002');
      await page.waitForFunction(() => document.querySelectorAll('[data-vl-item]:not([hidden])').length === 1);
      assert.match(await $('[data-vl-item]:visible').innerText(), /TEST-002/);
    });
    await check('Lịch sử · mở đúng bài và so điểm theo tỷ lệ', async () => {
      await open(routes.history);
      await $('[data-filter="passed"]').click();
      await $('[data-vs-expand]').click();
      assert.equal(await $('#quiz-1 tbody tr:visible').count(), 2);
      assert.match(await $('#quiz-1 summary').innerText(), /Cao nhất 4\/5/);
    });
    await check('Tiện ích · tìm và giữ yêu thích theo tài khoản', async () => {
      await open(routes.tools, 'sang');
      await $('#vm-find').fill('dao tao');
      await page.waitForFunction(() => document.querySelectorAll('#vm-tools [data-vm-item]:not([hidden])').length === 1);
      await $('[data-vm-item="1"] [data-vm-fav]').click();
      await page.reload();
      await $('#vm-find').fill('');
      await $('[data-vm-filter="fav"]').click();
      assert.equal(await $('#vm-tools [data-vm-item]:visible').count(), 1);
      assert.equal(await $('[data-vm-item="1"] [data-vm-fav]').getAttribute('aria-pressed'), 'true');
      await context.setExtraHTTPHeaders({'X-QA-Role':'empty'});
      await open(routes.tools, 'sang');
      await $('[data-vm-filter="fav"]').click();
      assert.equal(await $('#vm-tools [data-vm-item]:visible').count(), 0);
    });
    await check('Không phát sinh lỗi JavaScript hoặc thiếu tài nguyên', () => assert.deepEqual(errors, []));
  } finally {
    await browser.close();
  }
}

(async () => {
  await verifyAccess();
  await runBrowser();
  console.log('Verified checks: '+passed+' passed, '+failures.length+' failed.');
  if (failures.length) {
    console.error(failures);
    process.exitCode = 1;
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
