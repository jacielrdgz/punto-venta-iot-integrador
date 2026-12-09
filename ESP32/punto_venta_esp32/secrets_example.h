// Plantilla de credenciales: copia este archivo como secrets.h y llena los valores.
#pragma once

// WiFi (solo redes de 2.4 GHz)
#define WIFI_SSID     "TU_RED_WIFI"
#define WIFI_PASSWORD "TU_PASSWORD_WIFI"

// Backend del punto de venta: los usuarios autorizados se validan contra su base de datos
#define API_URL         "https://punto-venta-esp32.duckdns.org/backend/api"
#define LOGIN_UID_TOKEN "PEGA_AQUI_EL_LOGIN_UID_TOKEN"   // mismo valor que LOGIN_UID_TOKEN del .env del backend
// Hash de la estación ACTIVA de este ESP32: menú Estaciones -> "Hash para el ESP32".
// En el login de la web/app se elige esa misma estación.
#define ESTACION_HASH   "PEGA_AQUI_EL_HASH_DE_LA_ESTACION"

// ThingsBoard Cloud (access token del dispositivo)
#define TB_HOST  "thingsboard.cloud"
#define TB_PORT  1883
#define TB_TOKEN "PEGA_AQUI_EL_ACCESS_TOKEN_DE_THINGSBOARD"
