<?php
// Copy this file to config.php (same folder) on the hosting server and fill in
// the values from your hosting control panel. config.php is ignored by Git.
// Never put real credentials in this example file.

return [
    // Only for testing the web build locally, e.g. 'http://localhost:5050'.
    // Leave empty on the online server. Never use '*'.
    'allowed_origin' => '',

    // Time zone used in reminder emails.
    'timezone' => 'Asia/Beirut',

    'db' => [
        'host'     => '',   // e.g. the MySQL host name shown by your provider
        'port'     => 3306,
        'name'     => '',
        'user'     => '',
        'password' => '',
    ],

    // Outgoing email for verification codes. See docs/smtp-setup.md.
    'smtp' => [
        'host'       => '',     // from your email provider
        'port'       => 587,
        'encryption' => 'tls',  // 'tls' = STARTTLS (587), 'ssl' = port 465
        'username'   => '',
        'password'   => '',     // SMTP key or app password, NOT your normal password
        'from_email' => '',     // an address the provider has verified
        'from_name'  => 'PeerConnect',
    ],
];
