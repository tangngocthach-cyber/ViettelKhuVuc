<?php
require_once __DIR__ . '/includes/functions.php';
require_once __DIR__ . '/includes/vkv-download.php';

[$doc, $file] = vkv_document_selection($pdo);
vkv_send_file($file, static function () use ($doc, $file) {
    track_document_action((int)$doc['id'], 'download', $file['id']);
});
