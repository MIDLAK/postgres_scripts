#! /bin/bash

source ./secret.sh

# chmod +x pgdb_setup.sh
# логи ошибок можно найти в /var/lib/pgsql/data/log/postgresql-<сегодняшняя дата>

echo "[pgdb_setup | info]: Проверка наличия обновлений"

sudo apt-get update
sudo apt-get dist-upgrade -y
sudo apt-get install postgresql17-server

echo "[pgdb_setup | info]: Инициализация системных баз данных"

if [[ ! -f "/var/lib/pgsql/data/pg_hba.conf" ]]; then
        sudo /etc/init.d/postgresql initdb
        service postgresql start
        systemctl enable postgresql
fi

echo "[pgdb_setup | info]: Заполнение конфигурационных файлов"

# возникали проблемы с доступом к этому файлу у пользователя postgres
sudo chmod u+rw,g+r,o+r /var/lib/pgsql/data/PG_VERSION

# добавляю или меняю listen_addresses в postgresql.conf
CURRENT_IP=$(hostname --ip-address)
if grep -qE '^listen_addresses[^#]' /var/lib/pgsql/data/postgresql.conf; then
        # обновление строки (были случаи, что IP адрес поменялся)
        sed -i "s/^listen_addresses\s*=\s*.*$/listen_addresses = '$CURRENT_IP'/g" /var/lib/pgsql/data/postgresql.conf
else
        # добавление строки
        echo "listen_addresses = '$CURRENT_IP'" >> /var/lib/pgsql/data/postgresql.conf
fi

# TODO: не лучшее из решений предоставления доступа, изучить другие подходы (vakaluga@ya.ru, 24.09.2025)
ARG_COUNT=$#
if [[ "$ARG_COUNT" -gt 0 ]]; then
        TRUSTED_IPS=("$@")
else
        TRUSTED_IPS=("${DEFAULT_TRUSTED_IPS[@]}")
fi
echo "[pgdb_setup | info]: Доверенные IP адреса: $TRUSTED_IPS"

for TRUSTED_IP in "${TRUSTED_IPS[@]}"; do
        # есть ли незакомментированное правило для доверенного IP-адреса
        if grep -qE "^host\s+all\s+all\s+$TRUSTED_IP/32\s+trust" /var/lib/pgsql/data/pg_hba.conf; then
                continue
        fi

        # если правила нету, добавляю его
        echo "host all all $TRUSTED_IP/32 trust" >> /var/lib/pgsql/data/pg_hba.conf
done

echo "[pgdb_setup | info]: Перезапуск сервиса postresql"

sudo service postgresql restart

echo "[pgdb_setup | info]: Установка и настройка postresql завершена"
