#!/bin/bash

# === 🛠 Проверка аргументов ===
if [ "$#" -ne 3 ]; then
  echo "Использование: $0 <IP> <USERNAME> <fdb_paths.txt>"
  exit 1
fi

IP="$1"
USERNAME="$2"
PATHS_FILE="$3"
LOGFILE="fdb_path_results.log"
ISQL="isql-fb"

# 🔐 Ввод пароля (скрытый)
read -s -p "Введите пароль для пользователя $USERNAME: " PASSWORD
echo

# SQL-запрос
TMP_SQL="/tmp/isql_check.sql"
echo "SELECT 1 FROM RDB\$DATABASE;" > "$TMP_SQL"

# Цвета
GREEN="\033[0;32m"
YELLOW="\033[1;33m"
RED="\033[0;31m"
RESET="\033[0m"

# Проверка файла
if [[ ! -f "$PATHS_FILE" ]]; then
  echo -e "${RED}❌ Файл не найден: $PATHS_FILE${RESET}"
  exit 1
fi

> "$LOGFILE"
echo -e "${YELLOW}🔍 Проверка путей из $PATHS_FILE на сервере $IP...${RESET}"

while IFS= read -r DBPATH; do
  [[ -z "$DBPATH" ]] && continue

  echo -ne "Путь: $DBPATH ... "

  OUTPUT=$($ISQL -user "$USERNAME" -password "$PASSWORD" "$IP:$DBPATH" -i "$TMP_SQL" -q 2>&1)
  STATUS=$?

  if [[ $STATUS -eq 0 ]]; then
    echo -e "${GREEN}✅ Успешное подключение${RESET}"
    echo "[OK] $DBPATH" >> "$LOGFILE"
  else
    if echo "$OUTPUT" | grep -q -i "Your user name and password are not defined"; then
      echo -e "${YELLOW}❗ Отказ в доступе (неверный логин или SEC trigger)${RESET}"
      echo "[AUTH_ERROR] $DBPATH" >> "$LOGFILE"
    elif echo "$OUTPUT" | grep -q -i "SEC_ACCESS_DENIED"; then
      echo -e "${YELLOW}❗ SEC trigger заблокировал подключение${RESET}"
      echo "[SEC_TRIGGER_BLOCK] $DBPATH" >> "$LOGFILE"
    elif echo "$OUTPUT" | grep -q -i "No such file or directory"; then
      echo -e "${RED}❌ Файл не найден${RESET}"
      echo "[NOT_FOUND] $DBPATH" >> "$LOGFILE"
    else
      echo -e "${RED}❌ Ошибка: $OUTPUT${RESET}"
      echo "[ERROR] $DBPATH :: $OUTPUT" >> "$LOGFILE"
    fi
  fi

done < "$PATHS_FILE"

rm -f "$TMP_SQL"
echo -e "\n📄 Результаты записаны в ${YELLOW}$LOGFILE${RESET}"

