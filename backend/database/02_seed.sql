

USE sistema_creditos;

INSERT INTO clientes (
    id,
    tipo_documento,
    numero_documento,
    nombres,
    apellidos,
    correo,
    telefono,
    direccion,
    activo
) VALUES
(
    1,
    'CC',
    '1031646549',
    'Jesus David',
    'Sotaquira',
    'prueba@gmail.com',
    '3028232627',
    'Calle 62A Sur #99',
    TRUE
),
(
    2,
    'CE',
    '8459201',
    'Maria Fernanda',
    'Gomez Rios',
    'maria.gomez@ejemplo.com',
    '3104567890',
    'Carrera 15 #82-40',
    TRUE
),
(
    3,
    'NIT',
    '900123456-7',
    'Comercializadora Andina',
    'SAS',
    'contacto@andinasas.com',
    '6013456789',
    'Avenida El Dorado #68C-61',
    TRUE
);

INSERT INTO productos_credito (
    id,
    nombre,
    descripcion,
    tasa_interes_anual,
    tasa_mora_anual,
    plazo_min_meses,
    plazo_max_meses,
    monto_minimo,
    monto_maximo,
    activo
) VALUES
(
    1,
    'Libre inversión',
    'Crédito de consumo con tasa alta y plazos cortos',
    0.240000,   -- 24% anual
    0.360000,   -- 36% anual de mora
    6,
    36,
    500000.00,
    30000000.00,
    TRUE
),
(
    2,
    'Vehículo',
    'Crédito para compra de vehículo con tasa baja y plazos largos',
    0.120000,   -- 12% anual
    0.240000,   -- 24% anual de mora
    24,
    84,
    10000000.00,
    150000000.00,
    TRUE
);