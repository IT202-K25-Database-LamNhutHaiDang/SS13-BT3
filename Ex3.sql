DROP DATABASE IF EXISTS RikkeiClinicDB;
CREATE DATABASE RikkeiClinicDB;
USE RikkeiClinicDB;

CREATE TABLE Medicines (
    medicine_id INT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    price DECIMAL(18,2) NOT NULL,
    stock INT NOT NULL DEFAULT 0
);

INSERT INTO Medicines
(medicine_id, name, price, stock)
VALUES
(1, 'Amoxicillin 500mg', 15000, 100),
(2, 'Panadol Extra', 5000, 50),
(3, 'Vitamin C', 12000, 80),
(4, 'Paracetamol', 8000, 120);

-- PHÂN TÍCH & GIẢI PHÁP

/*
1. Bảng Price_Changes_Log dùng để lưu:
- Mã log
- Mã thuốc
- Giá cũ
- Giá mới
- Trạng thái thay đổi
- Số tiền chênh lệch
- Thời gian thay đổi

2. Trigger nên dùng:
BEFORE UPDATE

Lý do:
- Có thể kiểm tra dữ liệu NEW.price trước khi cập nhật
- Nếu giá <= 0 thì chặn ngay bằng SIGNAL

3. Logic OLD / NEW:
- OLD.price = giá cũ trước UPDATE
- NEW.price = giá mới sau UPDATE

4. Chỉ sinh log khi:
OLD.price <> NEW.price

5. Nếu:
NEW.price > OLD.price
=> 'TANG GIA'

NEW.price < OLD.price
=> 'GIAM GIA'
*/

-- TẠO BẢNG LOG

CREATE TABLE Price_Changes_Log (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    medicine_id INT NOT NULL,
    old_price DECIMAL(18,2) NOT NULL,
    new_price DECIMAL(18,2) NOT NULL,
    status_change VARCHAR(20) NOT NULL,
    difference_amount DECIMAL(18,2) NOT NULL,
    changed_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (medicine_id)
        REFERENCES Medicines(medicine_id)
);

-- TẠO TRIGGER KIỂM SOÁT GIÁ THUỐC

DELIMITER //

CREATE TRIGGER PreventInvalidMedicinePrice
BEFORE UPDATE ON Medicines
FOR EACH ROW
BEGIN

    -- CHẶN GIÁ KHÔNG HỢP LỆ

    IF NEW.price <= 0 THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
        'Loi: Gia thuoc moi khong hop le';

    END IF;

    -- CHỈ XỬ LÝ KHI GIÁ THAY ĐỔI

    IF OLD.price <> NEW.price THEN

        -- TRƯỜNG HỢP TĂNG GIÁ

        IF NEW.price > OLD.price THEN

            INSERT INTO Price_Changes_Log
            (
                medicine_id,
                old_price,
                new_price,
                status_change,
                difference_amount
            )
            VALUES
            (
                OLD.medicine_id,
                OLD.price,
                NEW.price,
                'TANG GIA',
                NEW.price - OLD.price
            );

        END IF;

        -- TRƯỜNG HỢP GIẢM GIÁ

        IF NEW.price < OLD.price THEN

            INSERT INTO Price_Changes_Log
            (
                medicine_id,
                old_price,
                new_price,
                status_change,
                difference_amount
            )
            VALUES
            (
                OLD.medicine_id,
                OLD.price,
                NEW.price,
                'GIAM GIA',
                OLD.price - NEW.price
            );

        END IF;

    END IF;

END //

DELIMITER ;

-- KIỂM THỬ HỆ THỐNG

-- TEST 1: TĂNG GIÁ HỢP LỆ

UPDATE Medicines
SET price = 18000
WHERE medicine_id = 1;

-- Kết quả:
-- Sinh log TANG GIA
-- Chênh lệch = 3000

-- TEST 2: GIẢM GIÁ HỢP LỆ

UPDATE Medicines
SET price = 4000
WHERE medicine_id = 2;

-- Kết quả:
-- Sinh log GIAM GIA
-- Chênh lệch = 1000


-- TEST 3: CẬP NHẬT TỒN KHO
-- KHÔNG ĐỔI GIÁ
-- KHÔNG SINH LOG

UPDATE Medicines
SET stock = 200
WHERE medicine_id = 3;

-- TEST 4: NHẬP GIÁ ÂM
-- BỊ CHẶN

UPDATE Medicines
SET price = -5000
WHERE medicine_id = 4;

-- Kết quả:
-- ERROR 1644 (45000):
-- Loi: Gia thuoc moi khong hop le

-- XEM DỮ LIỆU THUỐC

SELECT * FROM Medicines;

-- XEM LỊCH SỬ BIẾN ĐỘNG GIÁ

SELECT
    log_id,
    medicine_id,
    old_price,
    new_price,
    status_change,
    difference_amount,
    changed_at
FROM Price_Changes_Log
ORDER BY log_id;