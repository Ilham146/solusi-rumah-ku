FROM php:8.4-fpm-alpine

COPY --from=ghcr.io/mlocati/php-extension-installer /usr/bin/install-php-extensions /usr/local/bin/

RUN install-php-extensions \
    pdo_pgsql \
    pgsql \
    redis \
    intl \
    gd \
    zip \
    bcmath \
    opcache \
    pcntl \
    sockets \
    @composer

WORKDIR /var/www/html

EXPOSE 9000
CMD ["php-fpm"]