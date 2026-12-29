<?php
declare(strict_types=1);

// Loads the private settings from api/config.php, which lives outside the
// public web folder.
function load_config(): array
{
    $path = dirname(__DIR__) . '/config.php';
    if (!is_file($path)) {
        throw new RuntimeException('config.php is missing');
    }

    $config = require $path;
    foreach (['host', 'name', 'user'] as $key) {
        if (empty($config['db'][$key])) {
            throw new RuntimeException("Database setting '$key' is empty");
        }
    }
    return $config;
}
