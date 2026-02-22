CREATE SCHEMA session12_1;
USE session12_1;

-- 1. Bảng customers (Khách hàng)
CREATE TABLE customers (
    customer_id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(255) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    phone VARCHAR(20),
    address TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2. Bảng orders (Đơn hàng)
CREATE TABLE orders (
    order_id INT PRIMARY KEY AUTO_INCREMENT,
    customer_id INT NOT NULL,
    order_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    total_amount DECIMAL(10,2) DEFAULT 0,
    status ENUM('Pending', 'Completed', 'Cancelled') DEFAULT 'Pending',
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE
);

-- 3. Bảng products (Sản phẩm)
CREATE TABLE products (
    product_id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(255) NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 4. Bảng order_items (Chi tiết đơn hàng)
CREATE TABLE order_items (
    order_item_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    price DECIMAL(10,2) NOT NULL,
    FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE,
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- 5. Bảng inventory (Kho hàng)
CREATE TABLE inventory (
    product_id INT PRIMARY KEY,
    stock_quantity INT NOT NULL CHECK (stock_quantity >= 0),
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE
);

-- 6. Bảng payments (Thanh toán)
CREATE TABLE payments (
    payment_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    payment_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    amount DECIMAL(10,2) NOT NULL,
    payment_method ENUM('Credit Card', 'PayPal', 'Bank Transfer', 'Cash') NOT NULL,
    status ENUM('Pending', 'Completed', 'Failed') DEFAULT 'Pending',
    FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE
);
-- Trigger BEFORE INSERT:
-- Tạo Trigger kiểm tra số lượng tồn kho trước khi thêm sản phẩm vào order_items. 
-- Nếu không đủ, báo lỗi SQLSTATE '45000'.
DELIMITER //
CREATE TRIGGER check_quantity 
BEFORE INSERT
ON order_items
FOR EACH ROW
BEGIN 
DECLARE current_stock INT;
-- Tính tồn kho 
SELECT stock_quantity INTO current_stock
FROM inventory
WHERE product_id = NEW.product_id;

-- Nếu không đủ hàng
IF current_stock < NEW.quantity THEN 
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Số luong tồn kho không đủ';
ELSE 
-- Nếu đủ thì trừ kho
UPDATE inventory
SET stock_quantity = stock_quantity - NEW.quantity
WHERE product_id = NEW.product_id;
END IF;
END //
DELIMITER ;

-- Trigger AFTER INSERT:
-- Tạo Trigger cập nhật total_amount trong bảng orders
-- sau khi thêm một sản phẩm mới vào order_items.
DELIMITER //
CREATE TRIGGER after_insert_total_amount
AFTER INSERT 
ON order_items
FOR EACH ROW 
BEGIN 
UPDATE orders
SET total_amount = total_amount + (NEW.quantity * NEW.price)
WHERE order_id = NEW.order_id;
END //
DELIMITER ;

-- Trigger BEFORE UPDATE:
-- Tạo Trigger kiểm tra số lượng tồn kho trước khi cập nhật số lượng sản phẩm trong order_items. 
-- Nếu không đủ, báo lỗi SQLSTATE '45000'.
DELIMITER //
CREATE TRIGGER stock_quantity_before_update
BEFORE UPDATE 
ON order_items
FOR EACH ROW 
BEGIN
DECLARE current_stock INT;
DECLARE quantity_diff INT;
-- Kiểm tra số luọng chênh lệch
SET quantity_diff = NEW.quantity - OLD.quantity;
IF quantity_diff > 0 THEN
SELECT  stock_quantity INTO current_stock
FROM inventory
WHERE product_id = NEW.product_id;
IF current_stock < quantity_diff THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Số luọng trong kho không đủ';
END IF;
END IF;
END //
DELIMITER ;

-- Trigger AFTER UPDATE:
-- Tạo Trigger cập nhật lại total_amount 
-- trong bảng orders khi số lượng hoặc giá của một sản phẩm trong order_items thay đổi.
DELIMITER // 
CREATE TRIGGER after_update_total_amount
AFTER UPDATE 
ON order_items
FOR EACH ROW 
BEGIN 
UPDATE orders
SET total_amount = total_amount 
                                  - ( OLD.quantity * OLD.price )
                                  + ( NEW.quantity * NEW.price )
 WHERE order_id = NEW.order_id;                               
END //
DELIMITER ;

-- Trigger BEFORE DELETE:
-- Tạo Trigger ngăn chặn việc xóa một đơn hàng có trạng thái Completed trong bảng orders. 
-- Nếu cố gắng xóa, báo lỗi SQLSTATE '45000'.
DELIMITER //
CREATE TRIGGER prevent_delete_completed_order
BEFORE DELETE 
ON orders
FOR EACH ROW 
BEGIN
IF OLD.status = 'Completed' THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Không thể xoá đơn hàng.';
END IF;
END //
DELIMITER ;

-- Trigger AFTER DELETE:
-- Tạo Trigger hoàn trả số lượng sản phẩm vào kho (inventory)
-- sau khi một sản phẩm trong order_items bị xóa.
DELIMITER //
CREATE TRIGGER after_delete_return_inventory
AFTER DELETE 
ON order_items
FOR EACH ROW
BEGIN
UPDATE inventory
SET stock_quantity = stock_quantity + OLD.quantity
WHERE product_id = NEW.product_id ;
END //
DELIMITER ;
-- Sử dụng lệnh DROP TRIGGER để xóa tất cả các Trigger đã tạo.
DROP TRIGGER IF EXISTS trigger_name;
