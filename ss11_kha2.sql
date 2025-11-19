CREATE TABLE accounts (
    account_id SERIAL PRIMARY KEY,
    owner_name VARCHAR(100) NOT NULL,
    balance NUMERIC(10, 2) NOT NULL CHECK (balance >= 0) -- Số dư không âm
);

INSERT INTO accounts (owner_name, balance) VALUES
('A', 500.00), -- Tài khoản A có 500.00
('B', 300.00); -- Tài khoản B có 300.00

RAISE NOTICE '--- DỮ LIỆU BAN ĐẦU ---';
SELECT * FROM accounts ORDER BY account_id;


-- Yêu cầu 1: Thực hiện giao dịch chuyển tiền hợp lệ (COMMIT)
--------------------------------------------------------------------------------

-- Chuyển 100.00 từ A sang B
DECLARE
    transfer_amount NUMERIC(10, 2) := 100.00;
    account_a_id INT;
    account_b_id INT;
BEGIN
    -- Lấy ID tài khoản
    SELECT account_id INTO account_a_id FROM accounts WHERE owner_name = 'A';
    SELECT account_id INTO account_b_id FROM accounts WHERE owner_name = 'B';

    -- a. Dùng BEGIN; để bắt đầu transaction
    BEGIN;
        RAISE NOTICE 'Bắt đầu Transaction chuyển tiền (COMMIT)...';

        -- b. Cập nhật giảm số dư của A (bước 1)
        UPDATE accounts
        SET balance = balance - transfer_amount
        WHERE account_id = account_a_id;

        RAISE NOTICE 'Giảm % của tài khoản A.', transfer_amount;

        -- Kiểm tra xem số dư A sau khi trừ có hợp lệ không (ví dụ: không âm)
        IF (SELECT balance FROM accounts WHERE account_id = account_a_id) < 0 THEN
            RAISE EXCEPTION 'LỖI: Tài khoản A không đủ số dư để chuyển.';
        END IF;

        -- Tăng số dư của B (bước 2)
        UPDATE accounts
        SET balance = balance + transfer_amount
        WHERE account_id = account_b_id;

        RAISE NOTICE 'Tăng % cho tài khoản B.', transfer_amount;

        -- c. Dùng COMMIT; để hoàn tất
    COMMIT;
    RAISE NOTICE 'Transaction chuyển tiền thành công đã được COMMIT.';
END;
$$ LANGUAGE plpgsql;

-- d. Kiểm tra số dư mới của cả hai tài khoản sau COMMIT
RAISE NOTICE '--- KIỂM TRA SAU COMMIT ---';
-- Tài khoản A: 500.00 -> 400.00
-- Tài khoản B: 300.00 -> 400.00
SELECT * FROM accounts ORDER BY account_id;


-- Yêu cầu 2: Thử mô phỏng lỗi và Rollback
--------------------------------------------------------------------------------

-- Giả sử chuyển 100.00 từ A (hiện là 400.00) sang tài khoản C (không tồn tại)

DECLARE
    transfer_amount NUMERIC(10, 2) := 100.00;
    account_a_id INT;
BEGIN
    -- Lấy ID tài khoản A
    SELECT account_id INTO account_a_id FROM accounts WHERE owner_name = 'A';

    -- Bắt đầu Transaction lỗi
    BEGIN;
        RAISE NOTICE 'Bắt đầu Transaction lỗi (ROLLBACK)...';

        -- a. Giảm số dư của A (thao tác này vẫn thành công)
        UPDATE accounts
        SET balance = balance - transfer_amount
        WHERE account_id = account_a_id;
        
        RAISE NOTICE 'Giảm % của tài khoản A trong Transaction lỗi. Số dư hiện tại của A: %', (SELECT balance FROM accounts WHERE account_id = account_a_id);
        
        -- Giả định lỗi: Cố ý cập nhật sai account_id
        UPDATE accounts
        SET balance = balance + transfer_amount
        WHERE account_id = 9999; -- ID không tồn tại

        -- Kiểm tra số hàng được cập nhật
        IF NOT FOUND THEN
            -- Nếu không có tài khoản nào được cập nhật (account_id 9999 không tồn tại)
            RAISE NOTICE 'LỖI: Tài khoản nhận (ID 9999) không tồn tại. Kích hoạt hủy giao dịch.';
            
            -- c. Gọi ROLLBACK; khi xảy ra lỗi
            ROLLBACK;
            RAISE NOTICE 'Transaction thất bại đã được ROLLBACK.';
            RETURN;
        END IF;

        -- Nếu không có lỗi xảy ra, COMMIT (nhưng trong kịch bản này nó sẽ bị ROLLBACK ở trên)
    COMMIT;
    RAISE NOTICE 'Transaction thành công (Nên thất bại).';

EXCEPTION
    WHEN OTHERS THEN
        -- Nếu có bất kỳ lỗi nào khác xảy ra
        RAISE NOTICE 'LỖI KHÁC ĐÃ XẢY RA: %', SQLERRM;
        ROLLBACK;
        RAISE NOTICE 'Transaction thất bại đã được ROLLBACK.';
END;
$$ LANGUAGE plpgsql;

-- c. Kiểm tra lại số dư, đảm bảo không có thay đổi
RAISE NOTICE '--- KIỂM TRA SAU ROLLBACK ---';

SELECT * FROM accounts ORDER BY account_id;