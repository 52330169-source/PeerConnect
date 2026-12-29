<?php
declare(strict_types=1);

require_once __DIR__ . '/database.php';

const CAPTCHA_SECONDS = 300;
// No 0/O, 1/I/L: they are too easy to confuse.
const CAPTCHA_ALPHABET = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
const CAPTCHA_LENGTH = 5;

function captcha_hash(string $id, string $answer): string
{
    return hash('sha256', $id . ':' . strtoupper(trim($answer)));
}

// Stores a new challenge and returns its id with a PNG picture of the answer.
// The answer itself is never sent to the app or saved in readable form.
function captcha_create(): array
{
    $answer = '';
    for ($i = 0; $i < CAPTCHA_LENGTH; $i++) {
        $answer .= CAPTCHA_ALPHABET[random_int(0, strlen(CAPTCHA_ALPHABET) - 1)];
    }
    $id = bin2hex(random_bytes(16));

    $db = db();
    $db->exec('DELETE FROM captcha_challenges WHERE expires_at < UTC_TIMESTAMP() - INTERVAL 1 DAY');
    $db->prepare(
        'INSERT INTO captcha_challenges (id, answer_hash, expires_at)
         VALUES (?, ?, UTC_TIMESTAMP() + INTERVAL ' . CAPTCHA_SECONDS . ' SECOND)'
    )->execute([$id, captcha_hash($id, $answer)]);

    return ['id' => $id, 'png' => captcha_image($answer)];
}

// True if the answer is right. A challenge can be tried only ONCE, right or
// wrong: the single UPDATE below lets exactly one request claim it.
function captcha_consume(string $id, string $answer): bool
{
    if (!preg_match('/^[a-f0-9]{32}$/', $id)) {
        return false;
    }
    $db = db();
    $claim = $db->prepare(
        'UPDATE captcha_challenges SET used_at = UTC_TIMESTAMP()
         WHERE id = ? AND used_at IS NULL AND expires_at > UTC_TIMESTAMP()'
    );
    $claim->execute([$id]);
    if ($claim->rowCount() !== 1) {
        return false;
    }
    $row = $db->prepare('SELECT answer_hash FROM captcha_challenges WHERE id = ?');
    $row->execute([$id]);
    return hash_equals((string) $row->fetchColumn(), captcha_hash($id, $answer));
}

// Draws each character separately (tilted and shifted) with lines and dots on
// top, using only GD's built-in font so it works on any host.
function captcha_image(string $answer): string
{
    $width = 200;
    $height = 70;
    $image = imagecreatetruecolor($width, $height);
    $white = imagecolorallocate($image, 255, 255, 255);
    imagefill($image, 0, 0, $white);

    foreach (str_split($answer) as $i => $character) {
        $small = imagecreatetruecolor(13, 19);
        $back = imagecolorallocate($small, 255, 255, 255);
        imagefill($small, 0, 0, $back);
        $ink = imagecolorallocate($small, random_int(10, 40), random_int(30, 70), random_int(70, 110));
        imagestring($small, 5, 2, 2, $character, $ink);

        $big = imagescale($small, 33, 48, IMG_NEAREST_NEIGHBOUR);
        $turned = imagerotate($big, random_int(-22, 22), imagecolorallocate($big, 255, 255, 255));
        imagecolortransparent($turned, imagecolorexact($turned, 255, 255, 255));
        imagecopy(
            $image,
            $turned,
            8 + $i * 37 + random_int(-3, 3),
            random_int(0, 10),
            0,
            0,
            imagesx($turned),
            imagesy($turned)
        );
    }

    for ($i = 0; $i < 6; $i++) {
        $line = imagecolorallocate($image, random_int(20, 150), random_int(80, 170), random_int(110, 190));
        imageline($image, random_int(0, 40), random_int(0, $height), random_int(160, $width), random_int(0, $height), $line);
    }
    for ($i = 0; $i < 250; $i++) {
        $dot = imagecolorallocate($image, random_int(40, 180), random_int(60, 180), random_int(90, 200));
        imagesetpixel($image, random_int(0, $width - 1), random_int(0, $height - 1), $dot);
    }

    ob_start();
    imagepng($image);
    return (string) ob_get_clean();
}
