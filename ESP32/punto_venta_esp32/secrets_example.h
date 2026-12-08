// Plantilla de credenciales: copia este archivo como secrets.h y llena los valores.
#pragma once

// WiFi (solo redes de 2.4 GHz)
#define WIFI_SSID     "TU_RED_WIFI"
#define WIFI_PASSWORD "TU_PASSWORD_WIFI"

// Backend del punto de venta: los usuarios autorizados se validan contra su base de datos
#define API_URL         "https://punto-venta-esp32.duckdns.org/backend/api"
#define LOGIN_UID_TOKEN "PEGA_AQUI_EL_LOGIN_UID_TOKEN"   // mismo valor que LOGIN_UID_TOKEN del .env del backend
#define ESTACION_HASH   "est_7f9c2a4b8e1d6035a9c4e2b71f8d3062"

// ThingsBoard Cloud (access token del dispositivo)
#define TB_HOST  "thingsboard.cloud"
#define TB_PORT  1883
#define TB_TOKEN "PEGA_AQUI_EL_ACCESS_TOKEN_DE_THINGSBOARD"
