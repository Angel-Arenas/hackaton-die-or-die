-- =========================================
-- BASE DE DATOS: TechStore
-- =========================================
CREATE DATABASE Store;
GO

USE TechStore;
GO

-- =========================================
-- TABLA: USUARIOS (login del sistema)
-- =========================================
CREATE TABLE USUARIOS (
                          id_usuario  INT IDENTITY(1,1) PRIMARY KEY,
                          nombre      VARCHAR(100)  NOT NULL,
                          usuario     VARCHAR(50)   NOT NULL UNIQUE,
                          password    VARCHAR(100)  NOT NULL,
                          rol         VARCHAR(20)   NOT NULL CHECK (rol IN ('ADMIN','VENDEDOR')),
                          estado      BIT           NOT NULL DEFAULT 1,
    -- Campos de auditoría
                          created_at  DATETIME      NOT NULL DEFAULT GETDATE(),
                          updated_at  DATETIME      NULL,
                          deleted_at  DATETIME      NULL,
                          restored_at DATETIME      NULL
);
GO

-- =========================================
-- TABLA: CLIENTES
-- =========================================
CREATE TABLE CLIENTES (
                          id_cliente  INT IDENTITY(1,1) PRIMARY KEY,
                          nombre      VARCHAR(100)  NOT NULL,
                          dni         CHAR(8)       NOT NULL UNIQUE,
                          telefono    VARCHAR(15),
                          email       VARCHAR(100),
                          estado      BIT           NOT NULL DEFAULT 1,
    -- Campos de auditoría
                          created_at  DATETIME      NOT NULL DEFAULT GETDATE(),
                          updated_at  DATETIME      NULL,
                          deleted_at  DATETIME      NULL,
                          restored_at DATETIME      NULL
);
GO

-- =========================================
-- TABLA: PRODUCTOS (entidad maestra)
-- =========================================
CREATE TABLE PRODUCTOS (
                           id_producto INT IDENTITY(1,1) PRIMARY KEY,
                           nombre      VARCHAR(100)   NOT NULL,
                           descripcion VARCHAR(255),
                           categoria   VARCHAR(50)    NOT NULL,
                           precio      DECIMAL(10,2)  NOT NULL CHECK (precio >= 0),
                           stock       INT            NOT NULL CHECK (stock >= 0),
                           estado      BIT            NOT NULL DEFAULT 1,
    -- Campos de auditoría
                           created_at  DATETIME       NOT NULL DEFAULT GETDATE(),
                           updated_at  DATETIME       NULL,
                           deleted_at  DATETIME       NULL,
                           restored_at DATETIME       NULL
);
GO

-- =========================================
-- TABLA: VENTAS (cabecera)
-- =========================================
CREATE TABLE VENTAS (
                        id_venta   INT IDENTITY(1,1) PRIMARY KEY,
                        fecha      DATETIME      NOT NULL DEFAULT GETDATE(),
                        id_cliente INT           NOT NULL,
                        id_usuario INT           NOT NULL,
                        total      DECIMAL(10,2) NOT NULL DEFAULT 0,
                        CONSTRAINT FK_VENTAS_CLIENTES FOREIGN KEY (id_cliente) REFERENCES CLIENTES(id_cliente),
                        CONSTRAINT FK_VENTAS_USUARIOS FOREIGN KEY (id_usuario) REFERENCES USUARIOS(id_usuario)
);
GO

-- =========================================
-- TABLA: DETALLE_VENTA
-- =========================================
CREATE TABLE DETALLE_VENTA (
                               id_detalle      INT IDENTITY(1,1) PRIMARY KEY,
                               id_venta        INT           NOT NULL,
                               id_producto     INT           NOT NULL,
                               cantidad        INT           NOT NULL CHECK (cantidad > 0),
                               precio_unitario DECIMAL(10,2) NOT NULL,
    -- Columna calculada: se actualiza automaticamente cuando cambia cantidad o precio
                               subtotal        AS (cantidad * precio_unitario) PERSISTED,
                               CONSTRAINT FK_DETALLE_VENTAS    FOREIGN KEY (id_venta)    REFERENCES VENTAS(id_venta),
                               CONSTRAINT FK_DETALLE_PRODUCTOS FOREIGN KEY (id_producto) REFERENCES PRODUCTOS(id_producto)
);
GO

-- =========================================
-- STORED PROCEDURE: SP_REGISTRAR_VENTA
-- Registra una venta completa en una sola operacion.
-- Parametros: id del cliente, id del usuario, lista de productos en formato JSON
--
-- Ejemplo de llamada:
-- EXEC SP_REGISTRAR_VENTA
--   @id_cliente = 1,
--   @id_usuario = 1,
--   @productos_json = '[{"id_producto":1,"cantidad":2},{"id_producto":4,"cantidad":1}]'
-- =========================================
CREATE OR ALTER PROCEDURE SP_REGISTRAR_VENTA
    @id_cliente    INT,
    @id_usuario    INT,
    @productos_json NVARCHAR(MAX)   -- JSON con los productos: [{"id_producto":1,"cantidad":2},...]
    AS
BEGIN
    SET NOCOUNT ON;

BEGIN TRANSACTION;

BEGIN TRY
        DECLARE @id_venta INT;
        DECLARE @total    DECIMAL(10,2) = 0;

        -- 1. Crear la cabecera de la venta
INSERT INTO VENTAS (fecha, id_cliente, id_usuario, total)
VALUES (GETDATE(), @id_cliente, @id_usuario, 0);

SET @id_venta = SCOPE_IDENTITY(); -- ID de la venta recien creada

        -- 2. Insertar los detalles leyendo el JSON con OPENJSON
        --    OPENJSON parsea el arreglo JSON y retorna filas con id_producto y cantidad
INSERT INTO DETALLE_VENTA (id_venta, id_producto, cantidad, precio_unitario)
SELECT
    @id_venta,
    j.id_producto,
    j.cantidad,
    p.precio
FROM OPENJSON(@productos_json)
    WITH (
    id_producto INT  '$.id_producto',
    cantidad    INT  '$.cantidad'
    ) AS j
    INNER JOIN PRODUCTOS p ON p.id_producto = j.id_producto;

-- 3. Descontar stock de cada producto
UPDATE p
SET p.stock = p.stock - j.cantidad
    FROM PRODUCTOS p
        INNER JOIN OPENJSON(@productos_json)
WITH (
    id_producto INT '$.id_producto',
    cantidad    INT '$.cantidad'
    ) AS j ON j.id_producto = p.id_producto;

-- 4. Calcular y actualizar el total de la venta
UPDATE VENTAS
SET total = (
    SELECT SUM(subtotal)
    FROM DETALLE_VENTA
    WHERE id_venta = @id_venta
)
WHERE id_venta = @id_venta;

COMMIT TRANSACTION;

-- Retornar el id de la venta creada
SELECT @id_venta AS id_venta_creada;

END TRY
BEGIN CATCH
        -- Si ocurre cualquier error, revertir todo
ROLLBACK TRANSACTION;
        THROW; -- Re-lanza el error para que el cliente lo vea
END CATCH
END;
GO

-- =========================================
-- DATOS DE PRUEBA
-- =========================================

INSERT INTO USUARIOS (nombre, usuario, password, rol, created_at) VALUES
('Erick Ramos', 'admin', '12345', 'ADMIN', GETDATE()),
('Deybi Payco', 'deybi', '12345', 'VENDEDOR', GETDATE());

INSERT INTO CLIENTES (nombre, dni, telefono, email, created_at) VALUES
                                                                    ('Juan Perez',   '12345678', '987654321', 'juan@gmail.com',  GETDATE()),
                                                                    ('Maria Lopez',  '87654321', '912345678', 'maria@gmail.com', GETDATE());

INSERT INTO PRODUCTOS (nombre, descripcion, categoria, precio, stock, created_at) VALUES
                                                                                      ('iPhone 15',          '128GB, color negro',       'Celular',   3500.00, 10, GETDATE()),
                                                                                      ('Samsung A54',        '256GB, color azul',        'Celular',   1800.00, 15, GETDATE()),
                                                                                      ('Laptop HP Pavilion', '16GB RAM, 512GB SSD',      'Laptop',    2800.00,  5, GETDATE()),
                                                                                      ('Audifonos JBL',      'Bluetooth, resistente al agua', 'Accesorio', 150.00, 30, GETDATE());

-- Venta de prueba usando el stored procedure
EXEC SP_REGISTRAR_VENTA
    @id_cliente     = 1,
    @id_usuario     = 1,
    @productos_json = '[{"id_producto":1,"cantidad":1},{"id_producto":4,"cantidad":1}]';
GO



--  stored procedure Cliente

CREATE OR ALTER PROCEDURE SP_REGISTRAR_CLIENTE
    @nombre VARCHAR(100),
    @dni CHAR(8),
    @telefono VARCHAR(15) = NULL, -- El = NULL indica que es opcional
    @email VARCHAR(100) = NULL    -- El = NULL indica que es opcional
    AS
BEGIN
    -- Evita mensajes de conteo de filas en la consola para mejorar rendimiento
    SET NOCOUNT ON;

    -- 1. Insertamos directamente los datos en la tabla
    -- No enviamos 'estado' ni 'created_at' porque la tabla ya tiene valores DEFAULT
INSERT INTO CLIENTES (nombre, dni, telefono, email)
VALUES (@nombre, @dni, @telefono, @email);

-- 2. Devolvemos el ID que se acaba de generar automáticamente (IDENTITY)
-- Esto es muy útil para que el backend (Spring Boot) sepa qué ID se creó
SELECT SCOPE_IDENTITY() AS id_cliente_creado;
END;
GO

EXEC SP_REGISTRAR_CLIENTE
    @nombre = 'Carlos Mendoza',
    @dni = '76543210',
    @telefono = '999888777',
    @email = 'carlos@gmail.com';