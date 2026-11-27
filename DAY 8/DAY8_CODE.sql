
-- ============================================
-- HEXAWARE DAY 8 - SET 3
-- RETAIL INVENTORY RESERVATION
-- MYSQL 8.4
-- ============================================

-- STEP 1: CREATE DATABASE

CREATE DATABASE IF NOT EXISTS RetailInventoryDB;

USE RetailInventoryDB;


-- STEP 2: CREATE PRODUCTS TABLE

CREATE TABLE Products (
    product_id INT PRIMARY KEY,
    product_name VARCHAR(100) NOT NULL,
    category VARCHAR(50),
    quantity INT NOT NULL,
    price DECIMAL(10,2),
    CHECK (quantity >= 0)
);


-- STEP 3: CREATE CUSTOMERS TABLE

CREATE TABLE Customers (
    customer_id INT PRIMARY KEY,
    customer_name VARCHAR(100) NOT NULL,
    email VARCHAR(100)
);


-- STEP 4: CREATE ORDERS TABLE

CREATE TABLE Orders (
    order_id INT PRIMARY KEY AUTO_INCREMENT,
    customer_id INT NOT NULL,
    order_date DATE NOT NULL,
    status VARCHAR(30),
    FOREIGN KEY (customer_id)
        REFERENCES Customers(customer_id)
);


-- STEP 5: CREATE ORDER_ITEMS TABLE

CREATE TABLE Order_Items (
    order_item_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL,

    FOREIGN KEY (order_id)
        REFERENCES Orders(order_id),

    FOREIGN KEY (product_id)
        REFERENCES Products(product_id),

    CHECK (quantity > 0)
);


-- STEP 6: INSERT PRODUCT DATA

INSERT INTO Products VALUES
(1, 'Laptop', 'Electronics', 50, 50000),
(2, 'Mouse', 'Electronics', 8, 500),
(3, 'Keyboard', 'Electronics', 20, 1200),
(4, 'Chair', 'Furniture', 5, 3000),
(5, 'Table', 'Furniture', 40, 7000),
(6, 'Headphones', 'Accessories', 12, 2000);


-- STEP 7: INSERT CUSTOMER DATA

INSERT INTO Customers VALUES
(1, 'Arun', 'arun@gmail.com'),
(2, 'Kumar', 'kumar@gmail.com'),
(3, 'Priya', 'priya@gmail.com'),
(4, 'Ravi', 'ravi@gmail.com');


-- STEP 8: INSERT SAMPLE HISTORICAL ORDERS

INSERT INTO Orders (customer_id, order_date, status)
VALUES
(1, '2025-01-10', 'Completed'),
(2, '2025-01-15', 'Completed'),
(3, '2025-02-12', 'Completed'),
(4, '2025-02-20', 'Completed'),
(1, '2025-03-05', 'Completed'),
(2, '2025-03-18', 'Completed'),
(3, '2025-04-10', 'Completed');


-- STEP 9: INSERT ORDER ITEMS

INSERT INTO Order_Items
(order_id, product_id, quantity, unit_price)
VALUES
(1, 1, 2, 50000),
(1, 2, 10, 500),
(2, 3, 5, 1200),
(2, 4, 2, 3000),
(3, 1, 3, 50000),
(3, 2, 15, 500),
(4, 5, 4, 7000),
(4, 6, 5, 2000),
(5, 1, 1, 50000),
(5, 3, 10, 1200),
(6, 2, 8, 500),
(6, 4, 3, 3000),
(7, 1, 2, 50000),
(7, 5, 3, 7000),
(7, 6, 4, 2000);


-- ============================================
-- QUESTION 1
-- TRANSACTION AND ROLLBACK
-- ============================================

-- Create a procedure to place an order safely.

DELIMITER //

CREATE PROCEDURE PlaceOrder(
    IN p_customer_id INT,
    IN p_product_id INT,
    IN p_quantity INT
)
BEGIN

    DECLARE v_stock INT;
    DECLARE v_product_count INT;
    DECLARE v_order_id INT;
    DECLARE v_price DECIMAL(10,2);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    -- Validate quantity

    IF p_quantity <= 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Quantity must be greater than zero';
    END IF;

    -- Check product exists

    SELECT COUNT(*)
    INTO v_product_count
    FROM Products
    WHERE product_id = p_product_id;

    IF v_product_count = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Product not found';
    END IF;

    -- Lock product row and check stock

    SELECT quantity, price
    INTO v_stock, v_price
    FROM Products
    WHERE product_id = p_product_id
    FOR UPDATE;

    -- Check available stock

    IF v_stock < p_quantity THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Insufficient stock. Order cancelled';
    END IF;

    -- Insert order

    INSERT INTO Orders
    (customer_id, order_date, status)
    VALUES
    (p_customer_id, CURDATE(), 'Confirmed');

    SET v_order_id = LAST_INSERT_ID();

    -- Insert order item

    INSERT INTO Order_Items
    (order_id, product_id, quantity, unit_price)
    VALUES
    (v_order_id, p_product_id, p_quantity, v_price);

    -- Reduce product stock

    UPDATE Products
    SET quantity = quantity - p_quantity
    WHERE product_id = p_product_id;

    -- Save transaction

    COMMIT;

    SELECT
        'Order placed successfully' AS message,
        v_order_id AS order_id,
        v_stock AS old_stock,
        v_stock - p_quantity AS updated_stock;

END //

DELIMITER ;


-- TEST 1: SUCCESSFUL ORDER

CALL PlaceOrder(1, 1, 2);


-- CHECK UPDATED STOCK

SELECT * FROM Products
WHERE product_id = 1;


-- TEST 2: INSUFFICIENT STOCK

-- Mouse has only 8 units.
-- We try to order 20 units.

CALL PlaceOrder(2, 2, 20);


-- CHECK STOCK AFTER FAILED ORDER

SELECT * FROM Products
WHERE product_id = 2;


-- ============================================
-- QUESTION 2
-- CORRELATED SUBQUERY
-- FIND PRODUCTS BELOW CATEGORY AVERAGE
-- ============================================

SELECT
    product_id,
    product_name,
    category,
    quantity
FROM Products P
WHERE quantity < (
    SELECT AVG(quantity)
    FROM Products
    WHERE category = P.category
);


-- ============================================
-- QUESTION 3
-- CTE AND ROW_NUMBER
-- TOP THREE PRODUCTS BY SALES
-- ============================================

WITH ProductSales AS (

    SELECT
        P.product_id,
        P.product_name,
        P.category,
        SUM(OI.quantity * OI.unit_price) AS total_sales

    FROM Products P

    JOIN Order_Items OI
        ON P.product_id = OI.product_id

    JOIN Orders O
        ON OI.order_id = O.order_id

    WHERE O.status = 'Completed'

    GROUP BY
        P.product_id,
        P.product_name,
        P.category
),

RankedProducts AS (

    SELECT
        product_id,
        product_name,
        category,
        total_sales,

        ROW_NUMBER() OVER (
            PARTITION BY category
            ORDER BY total_sales DESC, product_id
        ) AS sales_rank

    FROM ProductSales
)

SELECT
    product_id,
    product_name,
    category,
    total_sales,
    sales_rank
FROM RankedProducts
WHERE sales_rank <= 3
ORDER BY category, sales_rank;


-- ============================================
-- QUESTION 4
-- LEAD AND LAG
-- MONTH-ON-MONTH SALES CHANGE
-- ============================================

WITH MonthlySales AS (

    SELECT
        OI.product_id,
        P.product_name,

        DATE_FORMAT(O.order_date, '%Y-%m') AS sales_month,

        SUM(OI.quantity * OI.unit_price) AS monthly_sales

    FROM Order_Items OI

    JOIN Orders O
        ON OI.order_id = O.order_id

    JOIN Products P
        ON OI.product_id = P.product_id

    WHERE O.status = 'Completed'

    GROUP BY
        OI.product_id,
        P.product_name,
        DATE_FORMAT(O.order_date, '%Y-%m')
)

SELECT
    product_id,
    product_name,
    sales_month,
    monthly_sales,

    LAG(monthly_sales) OVER (
        PARTITION BY product_id
        ORDER BY sales_month
    ) AS previous_month_sales,

    LEAD(monthly_sales) OVER (
        PARTITION BY product_id
        ORDER BY sales_month
    ) AS next_month_sales,

    monthly_sales -
    LAG(monthly_sales) OVER (
        PARTITION BY product_id
        ORDER BY sales_month
    ) AS sales_change

FROM MonthlySales

ORDER BY product_id, sales_month;


-- ============================================
-- QUESTION 5
-- ACID PROPERTIES
-- ============================================

-- Check table storage engine

SHOW TABLE STATUS
WHERE Name IN ('Products', 'Orders', 'Order_Items');
