FROM node:22-alpine AS frontend
WORKDIR /app
COPY package.json package-lock.json* ./
RUN if [ -f package-lock.json ]; then npm ci; else npm install --no-audit --no-fund; fi
COPY resources/ resources/
COPY vite.config.* ./
RUN npm run build

FROM composer:2 AS vendor
WORKDIR /app
COPY composer.json composer.lock* ./
RUN composer install \
    --no-dev \
    --no-interaction \
    --no-plugins \
    --no-scripts \
    --prefer-dist \
    --optimize-autoloader

FROM php:8.3-apache AS runtime
WORKDIR /var/www/html

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        default-mysql-client \
        curl \
        git \
        zip \
        unzip \
        libonig-dev \
        libzip-dev \
        libicu-dev \
    && update-ca-certificates \
    && docker-php-ext-install \
        pdo_mysql \
        mbstring \
        exif \
        pcntl \
        bcmath \
        zip \
        intl \
        opcache \
    && pecl install redis \
    && docker-php-ext-enable redis \
    && rm -rf /var/lib/apt/lists/*

ENV APACHE_DOCUMENT_ROOT=/var/www/html/public
RUN sed -ri -e 's!/var/www/html!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/sites-available/*.conf /etc/apache2/apache2.conf \
    && a2enmod rewrite alias \
    && echo "ServerName localhost" >> /etc/apache2/apache2.conf \
    && printf '%s\n' \
        'Alias /storage /var/www/html/storage/app/public' \
        '<Directory /var/www/html/storage/app/public>' \
        '    Options -Indexes +FollowSymLinks' \
        '    AllowOverride None' \
        '    Require all granted' \
        '</Directory>' \
        > /etc/apache2/conf-available/laravel-storage.conf \
        && a2enconf laravel-storage

COPY . .
COPY --from=vendor /app/vendor ./vendor
COPY --from=frontend /app/public/build ./public/build

RUN rm -rf /var/www/html/public/storage \
    && mkdir -p /var/www/html/storage/app/public/cars \
    && find /var/www/html/storage/app/public -name ".htaccess" -delete \
    && chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache \
    && chmod -R 775 /var/www/html/storage /var/www/html/bootstrap/cache

EXPOSE 80
CMD ["sh", "-c", "rm -rf bootstrap/cache/*.php public/storage && mkdir -p storage/app/public/cars && chown -R www-data:www-data storage bootstrap/cache && php artisan config:clear && php artisan migrate --force || true; exec apache2-foreground"]