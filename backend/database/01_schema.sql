DROP DATABASE IF EXISTS sistema_creditos;

CREATE DATABASE sistema_creditos
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE sistema_creditos;

-- 2. TABLAS INDEPENDIENTES (Padres)

-- 2.1 Tabla: clientes
CREATE TABLE clientes (
    id INT AUTO_INCREMENT PRIMARY KEY,
    tipo_documento ENUM('CC', 'CE', 'NIT', 'PASAPORTE') NOT NULL DEFAULT 'CC',
    numero_documento VARCHAR(30) NOT NULL,
    nombres VARCHAR(100) NOT NULL,
    apellidos VARCHAR(100) NOT NULL,
    correo VARCHAR(150) NULL,
    telefono VARCHAR(30) NULL,
    direccion VARCHAR(200) NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    fecha_registro DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_clientes_documento
        UNIQUE (tipo_documento, numero_documento),
    CONSTRAINT uq_clientes_correo
        UNIQUE (correo)
) ENGINE=InnoDB;

-- 2.2 Tabla: productos_credito
CREATE TABLE productos_credito (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL,
    descripcion VARCHAR(255) NULL,
    tasa_interes_anual DECIMAL(9, 6) NOT NULL CHECK (tasa_interes_anual >= 0),
    tasa_mora_anual DECIMAL(9, 6) NOT NULL CHECK (tasa_mora_anual >= 0),
    plazo_min_meses INT NOT NULL CHECK (plazo_min_meses > 0),
    plazo_max_meses INT NOT NULL CHECK (plazo_max_meses >= plazo_min_meses),
    monto_minimo DECIMAL(12, 2) NOT NULL CHECK (monto_minimo > 0),
    monto_maximo DECIMAL(12, 2) NOT NULL CHECK (monto_maximo >= monto_minimo),
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    fecha_creacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_productos_nombre
        UNIQUE (nombre)
) ENGINE=InnoDB;

-- 3. TABLAS DEPENDIENTES (En orden de FK)

-- 3.1 Tabla: prestamos
CREATE TABLE prestamos (
    id INT AUTO_INCREMENT PRIMARY KEY,
    cliente_id INT NOT NULL,
    producto_id INT NOT NULL,
    monto DECIMAL(12, 2) NOT NULL CHECK (monto > 0),
    tasa_interes_aplicada DECIMAL(9, 6) NOT NULL CHECK (tasa_interes_aplicada >= 0),
    tasa_mora_aplicada DECIMAL(9, 6) NOT NULL CHECK (tasa_mora_aplicada >= 0),
    plazo_meses INT NOT NULL CHECK (plazo_meses > 0),
    valor_cuota DECIMAL(12, 2) NOT NULL CHECK (valor_cuota > 0),
    saldo_capital DECIMAL(12, 2) NOT NULL CHECK (saldo_capital >= 0),
    fecha_desembolso DATE NOT NULL,
    estado ENUM('ACTIVO', 'EN_MORA', 'CANCELADO') NOT NULL DEFAULT 'ACTIVO',

    CONSTRAINT fk_prestamos_cliente
        FOREIGN KEY (cliente_id) REFERENCES clientes(id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_prestamos_producto
        FOREIGN KEY (producto_id) REFERENCES productos_credito(id)
        ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 3.2 Tabla: cuotas
CREATE TABLE cuotas (
    id INT AUTO_INCREMENT PRIMARY KEY,
    prestamo_id INT NOT NULL,
    numero_cuota INT NOT NULL CHECK (numero_cuota > 0),
    fecha_vencimiento DATE NOT NULL,

    capital_programado DECIMAL(12, 2) NOT NULL CHECK (capital_programado >= 0),
    interes_programado DECIMAL(12, 2) NOT NULL CHECK (interes_programado >= 0),

    capital_pagado DECIMAL(12, 2) NOT NULL DEFAULT 0.00 CHECK (capital_pagado >= 0),
    interes_pagado DECIMAL(12, 2) NOT NULL DEFAULT 0.00 CHECK (interes_pagado >= 0),

    mora_causada DECIMAL(12, 2) NOT NULL DEFAULT 0.00 CHECK (mora_causada >= 0),
    mora_pagada DECIMAL(12, 2) NOT NULL DEFAULT 0.00 CHECK (mora_pagada >= 0),

    saldo_capital_final DECIMAL(12, 2) NOT NULL CHECK (saldo_capital_final >= 0),
    estado ENUM('PENDIENTE', 'PARCIAL', 'PAGADA', 'EN_MORA') NOT NULL DEFAULT 'PENDIENTE',

    CONSTRAINT uq_cuotas_prestamo_numero
        UNIQUE (prestamo_id, numero_cuota),

    CONSTRAINT chk_cuotas_capital
        CHECK (capital_pagado <= capital_programado),
    CONSTRAINT chk_cuotas_interes
        CHECK (interes_pagado <= interes_programado),
    CONSTRAINT chk_cuotas_mora
        CHECK (mora_pagada <= mora_causada),

    CONSTRAINT fk_cuotas_prestamo
        FOREIGN KEY (prestamo_id) REFERENCES prestamos(id)
        ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 3.3 Tabla: movimientos (Ledger contable inmutable)
CREATE TABLE movimientos (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    prestamo_id INT NOT NULL,
    tipo ENUM('DESEMBOLSO', 'PAGO', 'REVERSO', 'CAUSACION_MORA') NOT NULL,
    valor DECIMAL(12, 2) NOT NULL CHECK (valor > 0),

    aplicado_mora DECIMAL(12, 2) NOT NULL DEFAULT 0.00 CHECK (aplicado_mora >= 0),
    aplicado_interes DECIMAL(12, 2) NOT NULL DEFAULT 0.00 CHECK (aplicado_interes >= 0),
    aplicado_capital DECIMAL(12, 2) NOT NULL DEFAULT 0.00 CHECK (aplicado_capital >= 0),

    detalle_aplicacion JSON NULL,
    movimiento_reversado_id BIGINT NULL,

    fecha_movimiento DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    observacion VARCHAR(255) NULL,

    CONSTRAINT chk_movimientos_cuadre
        CHECK (
            tipo IN ('DESEMBOLSO', 'CAUSACION_MORA')
            OR (aplicado_mora + aplicado_interes + aplicado_capital = valor)
        ),

    CONSTRAINT uq_movimientos_reversado
        UNIQUE (movimiento_reversado_id),

    CONSTRAINT fk_movimientos_prestamo
        FOREIGN KEY (prestamo_id) REFERENCES prestamos(id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_movimientos_reversado
        FOREIGN KEY (movimiento_reversado_id) REFERENCES movimientos(id)
        ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 4. ÍNDICES ADICIONALES (Optimización de consultas)

-- Cierre diario de mora: busca cuotas no pagadas por fecha de vencimiento
CREATE INDEX idx_cuotas_estado_vencimiento
    ON cuotas (estado, fecha_vencimiento);

-- Cartera de un cliente filtrada por estado (ej. préstamos activos o en mora)
CREATE INDEX idx_prestamos_cliente_estado
    ON prestamos (cliente_id, estado);

-- Reconstrucción histórica del ledger por préstamo y orden cronológico
CREATE INDEX idx_movimientos_prestamo_fecha
    ON movimientos (prestamo_id, fecha_movimiento);

-- Reportes financieros por tipo de movimiento y rango de fechas
CREATE INDEX idx_movimientos_tipo_fecha
    ON movimientos (tipo, fecha_movimiento);

-- 5. PROTECCIÓN DE INMUTABILIDAD DEL LEDGER (Triggers)

DELIMITER $$

CREATE TRIGGER trg_movimientos_no_update
BEFORE UPDATE ON movimientos
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Operacion no permitida: la tabla movimientos es inmutable (use un REVERSO).';
END$$

CREATE TRIGGER trg_movimientos_no_delete
BEFORE DELETE ON movimientos
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Operacion no permitida: no se pueden eliminar registros de movimientos.';
END$$

DELIMITER ;