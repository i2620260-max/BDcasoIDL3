#	sp_registrar_venta_y_actualizar_stock (Gestión de inventario):
  -----------------------------------------------------------------------------------------------
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_registrar_venta_y_actualizar_stock`(
    IN p_id_producto INT,
    IN p_cantidad INT
)
BEGIN
    DECLARE v_stock_actual INT;
    DECLARE v_precio DECIMAL(10,2);
    DECLARE v_id_venta INT;

    START TRANSACTION;

    SELECT stock, precio INTO v_stock_actual, v_precio
    FROM productos
    WHERE id_producto = p_id_producto
    FOR UPDATE;

    IF v_stock_actual IS NULL THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Producto no encontrado';
    ELSEIF v_stock_actual < p_cantidad THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Stock insuficiente';
    END IF;

    INSERT INTO ventas (total) VALUES (v_precio * p_cantidad);
    SET v_id_venta = LAST_INSERT_ID();

    INSERT INTO detalle_ventas (id_venta, id_producto, cantidad, subtotal)
    VALUES (v_id_venta, p_id_producto, p_cantidad, v_precio * p_cantidad);

    UPDATE productos
    SET stock = stock - p_cantidad
    WHERE id_producto = p_id_producto;
--------------------------------------------------------------------------------------------
#	sp_reporte_ventas (Informes semanales y mensuales
  -----------------------------------------------------------------------------------------
  CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_reporte_ventas`(
    IN p_tipo VARCHAR(10) -- Escribir 'SEMANA' o 'MES'
)
BEGIN
    IF p_tipo = 'SEMANA' THEN
        SELECT
            YEARWEEK(v.fecha_venta, 1) AS periodo,
            p.nombre AS producto_mas_vendido,
            c.nombre AS categoria,
            pr.nombre AS proveedor,
            SUM(dv.cantidad) AS unidades_vendidas,
            SUM(dv.subtotal) AS ingresos_totales
        FROM detalle_ventas dv
        JOIN ventas v ON dv.id_venta = v.id_venta
        JOIN productos p ON dv.id_producto = p.id_producto
        JOIN categorias c ON p.id_categoria = c.id_categoria
        JOIN proveedores pr ON p.id_proveedor = pr.id_proveedor
        GROUP BY periodo, p.id_producto, p.nombre, c.id_categoria, c.nombre, pr.id_proveedor, pr.nombre
        ORDER BY periodo DESC, unidades_vendidas DESC;
    ELSE
        SELECT
            DATE_FORMAT(v.fecha_venta, '%Y-%m') AS periodo,
            p.nombre AS producto_mas_vendido,
            c.nombre AS categoria,
            pr.nombre AS proveedor,
            SUM(dv.cantidad) AS unidades_vendidas,
            SUM(dv.subtotal) AS ingresos_totales
        FROM detalle_ventas dv
        JOIN ventas v ON dv.id_venta = v.id_venta
        JOIN productos p ON dv.id_producto = p.id_producto
        JOIN categorias c ON p.id_categoria = c.id_categoria
        JOIN proveedores pr ON p.id_proveedor = pr.id_proveedor
        GROUP BY periodo, p.id_producto, p.nombre, c.id_categoria, c.nombre, pr.id_proveedor, pr.nombre
        ORDER BY periodo DESC, ingresos_totales DESC;
    END IF;
END
  ------------------------------------------------------------------------------------------------------------------
  #	sp_consulta_integral_operaciones (Consultas complejas): 
  ------------------------------------------------------------------------------------------------------------------
  CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_consulta_integral_operaciones`(
    IN p_stock_minimo INT -- Ej: si pones 5, todo lo que tenga 5 o menos saldrá como urgente
)
BEGIN
    SELECT
        pr.nombre AS proveedor,
        c.nombre AS categoria,
        p.nombre AS producto,
        p.stock AS stock_actual,
        COALESCE(SUM(dv.cantidad), 0) AS total_vendido,
        COALESCE(SUM(dv.subtotal), 0) AS facturacion_total,
        CASE
            WHEN p.stock <= p_stock_minimo THEN 'REPONER URGENTE'
            ELSE 'OK'
        END AS estado_inventario
    FROM productos p
    JOIN proveedores pr ON p.id_proveedor = pr.id_proveedor
    JOIN categorias c ON p.id_categoria = c.id_categoria
    LEFT JOIN detalle_ventas dv ON p.id_producto = dv.id_producto
    GROUP BY pr.id_proveedor, pr.nombre, c.id_categoria, c.nombre, p.id_producto, p.nombre, p.stock
    ORDER BY estado_inventario ASC, facturacion_total DESC;
END

    COMMIT;
END
