<?php
/**
 * D-147: TickLO app 1.0.6 and older call https://ticklo.bkrtechsolutions.com/api/app/...
 * This passes those POST requests, unchanged, to the same path on the new website and returns
 * its answer. It only ever talks to UPSTREAM, only for /api/app/, and stores or logs nothing.
 * The new website still checks the login token and every permission itself.
 * Delete this folder's files once nobody uses those app versions.
 */
const UPSTREAM = 'https://tickloapp.site';
const MAX_BODY_BYTES = 12 * 1024 * 1024; // the website allows 11 MB

// The forms of app 1.0.6 that never send two fields with one name, so PHP's own reading of
// them loses nothing. Not here: promo.save and ambassadors.saveSettings, which do.
const SIMPLE_FORMS = [
    'events.create', 'events.update', 'org.create', 'org.update', 'org.updateHead', 'sessions.save',
    'print.batchOptions', 'print.void', 'print.sharedStock', 'print.saveSeller', 'print.range',
    'print.addCash', 'print.setBuyer', 'ambassadors.addPayout',
];

function answer(int $status, string $error): void
{
    http_response_code($status);
    header('Content-Type: application/json');
    header('Cache-Control: no-store');
    echo json_encode(['ok' => false, 'error' => $error]);
    exit;
}

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
$path = (string) parse_url($_SERVER['REQUEST_URI'] ?? '', PHP_URL_PATH);

// Opened directly in a browser: says whether the file is installed correctly.
if ($method === 'GET' && $path === '/ticklo-app-api.php') {
    header('Content-Type: application/json');
    header('Cache-Control: no-store');
    $full = !filter_var(ini_get('enable_post_data_reading'), FILTER_VALIDATE_BOOLEAN);
    echo json_encode(['ok' => function_exists('curl_init'), 'forms' => $full ? 'full' : 'basic']);
    exit;
}
if ($method !== 'POST' || !preg_match('#^/api/app(/[A-Za-z0-9_-]+)+$#', $path)) {
    answer(404, 'Not found.');
}

$length = (int) ($_SERVER['CONTENT_LENGTH'] ?? 0);
if ($length > MAX_BODY_BYTES) {
    answer(413, 'The photos are too big. Each must be 5 MB or smaller.');
}
$type = str_replace(["\r", "\n"], '', $_SERVER['CONTENT_TYPE'] ?? '');
$headers = ['Accept: application/json', 'Expect:'];
$auth = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
if ($auth !== '') {
    $headers[] = 'Authorization: ' . str_replace(["\r", "\n"], '', $auth);
}
if (filter_var($_SERVER['REMOTE_ADDR'] ?? '', FILTER_VALIDATE_IP)) {
    $headers[] = 'X-Forwarded-For: ' . $_SERVER['REMOTE_ADDR'];
}

$body = (string) file_get_contents('php://input');
if ($body === '' && $length > 0 && stripos($type, 'multipart/form-data') === 0) {
    // PHP already took the form apart (.user.ini is not active) and kept only the last of
    // several fields with one name: rebuild the forms without such fields, refuse the others.
    $proof = preg_match('#^/api/app/orders/[0-9a-fA-F-]{36}/proof$#', $path) === 1;
    $simple = $path === '/api/app/action' && in_array($_POST['$name'] ?? '', SIMPLE_FORMS, true);
    if (!$proof && !$simple) {
        answer(503, 'Please do this on the TickLO website for now: tickloapp.site');
    }
    $body = $_POST;
    foreach ($_FILES as $field => $file) {
        if (!is_string($file['tmp_name']) || $file['error'] !== UPLOAD_ERR_OK) {
            answer(400, 'The photo could not be uploaded. Please try a smaller one.');
        }
        $body[$field] = new CURLFile($file['tmp_name'], $file['type'], $file['name']);
    }
    if (!$body) {
        answer(400, 'The photo could not be uploaded. Please try a smaller one.');
    }
} else {
    if (strlen($body) !== $length) {
        answer(400, 'The upload was cut off. Please try again.');
    }
    $headers[] = 'Content-Type: ' . ($type !== '' ? $type : 'application/json');
}

// One try only: sending a booking twice could book twice.
$retryAfter = null;
$curl = curl_init(UPSTREAM . $path);
curl_setopt_array($curl, [
    CURLOPT_POST => true,
    CURLOPT_POSTFIELDS => $body,
    CURLOPT_HTTPHEADER => $headers,
    CURLOPT_RETURNTRANSFER => true,
    CURLOPT_FOLLOWLOCATION => false,
    CURLOPT_CONNECTTIMEOUT => 10,
    CURLOPT_TIMEOUT => 40, // the app gives up after 45 seconds
    CURLOPT_HEADERFUNCTION => function ($c, string $line) use (&$retryAfter): int {
        if (preg_match('/^retry-after:\s*(\d+)\s*$/i', $line, $m)) {
            $retryAfter = $m[1];
        }
        return strlen($line);
    },
]);
$response = curl_exec($curl);
$status = (int) curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
$responseType = (string) curl_getinfo($curl, CURLINFO_CONTENT_TYPE);

if ($response === false || $status < 200 || ($status >= 300 && $status < 400)) {
    answer(502, 'TickLO could not answer right now. Check My tickets before you try again.');
}
http_response_code($status);
header('Content-Type: ' . ($responseType !== '' ? $responseType : 'application/json'));
header('Cache-Control: no-store');
if ($retryAfter !== null) {
    header('Retry-After: ' . $retryAfter);
}
echo $response;
