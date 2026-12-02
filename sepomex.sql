SET NAMES 'UTF8';
DROP DATABASE IF EXISTS db_sepomex;
CREATE DATABASE IF NOT EXISTS db_sepomex DEFAULT CHARACTER SET 'UTF8';
USE db_sepomex;

/* Tabla para cargar el archivo de texto de sepomex */

CREATE TABLE bd_sepomex (
    d_codigo            VARCHAR(10),
    d_asenta            VARCHAR(150),
    d_tipo_asenta       VARCHAR(100),
    d_mnpio             VARCHAR(150),
    d_estado            VARCHAR(100),
    d_ciudad            VARCHAR(150),
    d_CP                VARCHAR(10),
    c_estado            VARCHAR(10),
    c_oficina           VARCHAR(10),
    c_cp                VARCHAR(10),
    c_tipo_asenta       VARCHAR(10),
    c_mnpio             VARCHAR(10),
    id_asenta_cpcons    VARCHAR(10),
    d_zona              VARCHAR(20),
    c_cve_ciudad        VARCHAR(10)
) DEFAULT CHARACTER SET utf8;

/* Tablas para la normalización */

CREATE TABLE estados (
    c_estado            CHAR(2) NOT NULL,
    d_estado            VARCHAR(100) NOT NULL,
    PRIMARY KEY (c_estado)
) DEFAULT CHARACTER SET utf8;

CREATE TABLE tipos_asentamiento (
    c_tipo_asenta       CHAR(2) NOT NULL,
    d_tipo_asenta       VARCHAR(50) NOT NULL,
    PRIMARY KEY (c_tipo_asenta)
) DEFAULT CHARACTER SET utf8;

CREATE TABLE zonas (
    id_zona             INT NOT NULL AUTO_INCREMENT,
    d_zona              VARCHAR(10) NOT NULL,
    PRIMARY KEY (id_zona)
) DEFAULT CHARACTER SET utf8;

CREATE TABLE municipios (
    c_mnpio             CHAR(3) NOT NULL,
    c_estado            CHAR(2) NOT NULL,
    d_mnpio             VARCHAR(100) NOT NULL,
    PRIMARY KEY (c_mnpio, c_estado),
    FOREIGN KEY (c_estado) REFERENCES estados(c_estado)
) DEFAULT CHARACTER SET utf8;

CREATE TABLE ciudades (
    c_cve_ciudad        CHAR(3) NOT NULL,
    c_estado            CHAR(2) NOT NULL,
    d_ciudad            VARCHAR(100) NOT NULL,
    PRIMARY KEY (c_cve_ciudad, c_estado),
    FOREIGN KEY (c_estado) REFERENCES estados(c_estado)
) DEFAULT CHARACTER SET utf8;

CREATE TABLE codigos_postales (
    d_codigo            CHAR(5) NOT NULL,
    c_cp                CHAR(5),
    c_oficina           CHAR(5),
    c_mnpio             CHAR(3) NOT NULL,
    c_cve_ciudad        CHAR(3),
    id_zona             INT,
    c_estado            CHAR(2) NOT NULL,
    PRIMARY KEY (d_codigo),
    FOREIGN KEY (c_mnpio, c_estado) REFERENCES municipios(c_mnpio, c_estado),
    FOREIGN KEY (c_cve_ciudad, c_estado) REFERENCES ciudades(c_cve_ciudad, c_estado),
    FOREIGN KEY (id_zona) REFERENCES zonas(id_zona)
) DEFAULT CHARACTER SET utf8;

CREATE TABLE asentamientos (
    id_asenta_cp_cons   CHAR(4) NOT NULL,
    d_codigo            CHAR(5) NOT NULL,
    d_asenta            VARCHAR(100) NOT NULL,
    c_tipo_asenta       CHAR(2) NOT NULL,
    PRIMARY KEY (id_asenta_cp_cons, d_codigo),
    FOREIGN KEY (d_codigo) REFERENCES codigos_postales(d_codigo),
    FOREIGN KEY (c_tipo_asenta) REFERENCES tipos_asentamiento(c_tipo_asenta)
) DEFAULT CHARACTER SET utf8;

/*Cargar archivos del documento*/

SET FOREIGN_KEY_CHECKS = 0;
SET UNIQUE_CHECKS = 0;

LOAD DATA LOCAL INFILE 'sepomex.txt'
INTO TABLE bd_sepomex
CHARACTER SET latin1
FIELDS TERMINATED BY '|'
LINES TERMINATED BY '\r\n'
IGNORE 2 LINES;

/* Repartir los datos a sus respectivas tablas para normalizar */

START TRANSACTION;

INSERT INTO estados (c_estado, d_estado)
SELECT LPAD(c_estado, 2, '0'), MAX(d_estado)
FROM bd_sepomex WHERE c_estado IS NOT NULL AND c_estado != ''
GROUP BY c_estado;

INSERT INTO tipos_asentamiento (c_tipo_asenta, d_tipo_asenta)
SELECT LPAD(c_tipo_asenta, 2, '0'), MAX(d_tipo_asenta)
FROM bd_sepomex WHERE c_tipo_asenta IS NOT NULL AND c_tipo_asenta != ''
GROUP BY c_tipo_asenta;

INSERT INTO zonas (d_zona)
SELECT DISTINCT d_zona FROM bd_sepomex WHERE d_zona IS NOT NULL AND d_zona != '';
 
INSERT INTO municipios (c_mnpio, c_estado, d_mnpio)
SELECT LPAD(c_mnpio, 3, '0'), LPAD(c_estado, 2, '0'), MAX(d_mnpio)
FROM bd_sepomex
WHERE c_mnpio IS NOT NULL AND c_mnpio != ''
GROUP BY c_mnpio, c_estado;

INSERT INTO ciudades (c_cve_ciudad, c_estado, d_ciudad)
SELECT LPAD(c_cve_ciudad, 3, '0'), LPAD(c_estado, 2, '0'), MAX(d_ciudad)
FROM bd_sepomex
WHERE c_cve_ciudad IS NOT NULL AND c_cve_ciudad != '' AND d_ciudad IS NOT NULL AND d_ciudad != ''
GROUP BY c_cve_ciudad, c_estado;

INSERT INTO codigos_postales (d_codigo, c_cp, c_oficina, c_estado, c_mnpio, c_cve_ciudad, id_zona)
SELECT
    LPAD(t.d_codigo, 5, '0'),
    MAX(t.c_cp),
    MAX(LPAD(t.c_oficina, 5, '0')),
    MAX(LPAD(t.c_estado, 2, '0')),
    MAX(LPAD(t.c_mnpio, 3, '0')),
    MIN(IF(t.c_cve_ciudad IS NOT NULL AND t.c_cve_ciudad != '', LPAD(t.c_cve_ciudad, 3, '0'), NULL)),
    MAX(z.id_zona)
FROM bd_sepomex t
LEFT JOIN zonas z ON t.d_zona = z.d_zona
WHERE t.d_codigo IS NOT NULL AND t.d_codigo != ''
GROUP BY t.d_codigo;

INSERT INTO asentamientos (id_asenta_cp_cons, d_codigo, d_asenta, c_tipo_asenta)
SELECT DISTINCT
    LPAD(id_asenta_cpcons, 4, '0'),
    LPAD(d_codigo, 5, '0'),
    d_asenta,
    LPAD(c_tipo_asenta, 2, '0')
FROM bd_sepomex
WHERE id_asenta_cpcons IS NOT NULL AND d_codigo IS NOT NULL;

COMMIT;

SET FOREIGN_KEY_CHECKS = 1;
SET UNIQUE_CHECKS = 1;


/* Creación de vistas para que aparezca igual que en la página y archivo csv */

CREATE OR REPLACE VIEW sepomex_completa AS
SELECT 
    cp.d_codigo AS d_codigo,
    a.d_asenta AS d_asenta,
    ta.d_tipo_asenta AS d_tipo_asenta,
    m.d_mnpio AS d_mnpio,
    e.d_estado AS d_estado,
    IFNULL(c.d_ciudad, '') AS d_ciudad,
    cp.c_oficina AS d_CP,
    cp.c_estado AS c_estado,
    cp.c_oficina AS c_oficina,
    cp.c_cp AS c_CP,                           
    a.c_tipo_asenta AS c_tipo_asenta,
    cp.c_mnpio AS c_mnpio,
    a.id_asenta_cp_cons AS id_asenta_cpcons,
    z.d_zona AS d_zona,
    IFNULL(cp.c_cve_ciudad, '') AS c_cve_ciudad
FROM asentamientos a
INNER JOIN codigos_postales cp ON a.d_codigo = cp.d_codigo
INNER JOIN estados e           ON cp.c_estado = e.c_estado
INNER JOIN municipios m        ON cp.c_mnpio = m.c_mnpio AND cp.c_estado = m.c_estado
INNER JOIN tipos_asentamiento ta ON a.c_tipo_asenta = ta.c_tipo_asenta
INNER JOIN zonas z             ON cp.id_zona = z.id_zona
LEFT JOIN ciudades c           ON cp.c_cve_ciudad = c.c_cve_ciudad AND cp.c_estado = c.c_estado
ORDER BY d_codigo ASC;

CREATE OR REPLACE VIEW sepomex AS
SELECT 
    cp.d_codigo AS CP,
    a.d_asenta AS Asentamiento,
    ta.d_tipo_asenta AS Tipo_Asentamiento,
    m.d_mnpio AS Municipio,
    e.d_estado AS Estado,
    c.d_ciudad AS Ciudad,
    cp.c_oficina AS Oficina
FROM asentamientos a
INNER JOIN codigos_postales cp ON a.d_codigo = cp.d_codigo
INNER JOIN estados e           ON cp.c_estado = e.c_estado
INNER JOIN municipios m        ON cp.c_mnpio = m.c_mnpio AND cp.c_estado = m.c_estado
INNER JOIN tipos_asentamiento ta ON a.c_tipo_asenta = ta.c_tipo_asenta
LEFT JOIN ciudades c           ON cp.c_cve_ciudad = c.c_cve_ciudad AND cp.c_estado = c.c_estado
ORDER BY CP ASC;
