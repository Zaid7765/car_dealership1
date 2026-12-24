<?php

namespace App\Providers;

use Illuminate\Support\Facades\Config;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\ServiceProvider;
use PDO;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        //
    }

    public function boot(): void
    {
        $caPath = env('MYSQL_ATTR_SSL_CA')
            ?: (file_exists('/etc/secrets/ca.pem') ? '/etc/secrets/ca.pem' : storage_path('certs/ca.pem'));

        if (is_string($caPath) && file_exists($caPath)) {
            $sslCaAttr = defined('Pdo\\Mysql::ATTR_SSL_CA')
                ? constant('Pdo\\Mysql::ATTR_SSL_CA')
                : PDO::MYSQL_ATTR_SSL_CA;

            $sslVerifyAttr = defined('Pdo\\Mysql::ATTR_SSL_VERIFY_SERVER_CERT')
                ? constant('Pdo\\Mysql::ATTR_SSL_VERIFY_SERVER_CERT')
                : PDO::MYSQL_ATTR_SSL_VERIFY_SERVER_CERT;

            $options = Config::get('database.connections.mysql.options', []);
            $options[$sslCaAttr] = $caPath;
            $options[$sslVerifyAttr] = env('MYSQL_ATTR_SSL_VERIFY_SERVER_CERT') !== null
                ? filter_var(env('MYSQL_ATTR_SSL_VERIFY_SERVER_CERT'), FILTER_VALIDATE_BOOLEAN)
                : false;

            Config::set('database.connections.mysql.options', $options);
            DB::purge('mysql');
        }
    }
}