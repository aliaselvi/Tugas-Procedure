CREATE DATABASE IF NOT EXISTS mahasiswa;
USE mahasiswa;

CREATE TABLE mahasiswa (
    id_mahasiswa INT PRIMARY KEY,
    nama_mahasiswa VARCHAR(100) NOT NULL,
    rata_rata DECIMAL(5,2)
);

CREATE TABLE matakuliah (
    id_matakuliah INT PRIMARY KEY,
    nama_matakuliah VARCHAR(100) NOT NULL
);

CREATE TABLE nilai (
    id_nilai INT AUTO_INCREMENT PRIMARY KEY,
    id_mahasiswa INT,
    id_matakuliah INT,
    nilai INT,
    FOREIGN KEY (id_mahasiswa) REFERENCES mahasiswa(id_mahasiswa),
    FOREIGN KEY (id_matakuliah) REFERENCES matakuliah(id_matakuliah)
);

INSERT INTO mahasiswa VALUES
(1, 'Budi', NULL),
(2, 'Siti', NULL),
(3, 'Agus', NULL);

INSERT INTO matakuliah VALUES
(1, 'Matematika'),
(2, 'Fisika'),
(3, 'Kimia');

INSERT INTO nilai (id_mahasiswa, id_matakuliah, nilai) VALUES
(1, 1, 85),
(2, 1, 90),
(3, 2, 78);

DELIMITER //

CREATE PROCEDURE tambah_nilai (
    IN p_id_mahasiswa INT,
    IN p_id_matakuliah INT,
    IN p_nilai INT
)
BEGIN
    INSERT INTO nilai (id_mahasiswa, id_matakuliah, nilai)
    VALUES (p_id_mahasiswa, p_id_matakuliah, p_nilai);
END//

CREATE PROCEDURE update_nilai (
    IN p_id_mahasiswa INT,
    IN p_id_matakuliah INT,
    IN p_nilai INT
)
BEGIN
    UPDATE nilai
    SET nilai = p_nilai
    WHERE id_mahasiswa = p_id_mahasiswa
      AND id_matakuliah = p_id_matakuliah;
END//

CREATE PROCEDURE delete_nilai (
    IN p_id_nilai INT
)
BEGIN
    DELETE FROM nilai
    WHERE id_nilai = p_id_nilai;
END//

CREATE FUNCTION hitung_rata_rata (p_id_mahasiswa INT)
RETURNS DECIMAL(5,2)
DETERMINISTIC
BEGIN
    DECLARE rata DECIMAL(5,2);

    SELECT AVG(nilai) INTO rata
    FROM nilai
    WHERE id_mahasiswa = p_id_mahasiswa;

    RETURN COALESCE(rata, 0);
END//

CREATE FUNCTION get_nama_matakuliah (p_id_matakuliah INT)
RETURNS VARCHAR(100)
DETERMINISTIC
BEGIN
    DECLARE nama VARCHAR(100);

    SELECT nama_matakuliah INTO nama
    FROM matakuliah
    WHERE id_matakuliah = p_id_matakuliah;

    RETURN COALESCE(nama, 'Tidak Diketahui');
END//

CREATE FUNCTION get_jumlah_mahasiswa()
RETURNS INT
DETERMINISTIC
BEGIN
    DECLARE total INT;

    SELECT COUNT(*) INTO total
    FROM mahasiswa;

    RETURN total;
END//

CREATE PROCEDURE cek_status_mahasiswa (
    IN p_id_mahasiswa INT,
    OUT p_status VARCHAR(50)
)
BEGIN
    DECLARE rata DECIMAL(5,2);

    SELECT AVG(nilai) INTO rata
    FROM nilai
    WHERE id_mahasiswa = p_id_mahasiswa;

    IF rata >= 85 THEN
        SET p_status = 'Sangat Baik';
    ELSEIF rata >= 70 THEN
        SET p_status = 'Baik';
    ELSE
        SET p_status = 'Perlu Perbaikan';
    END IF;
END//

CREATE PROCEDURE kategori_mahasiswa (
    IN p_id_mahasiswa INT,
    OUT p_kategori VARCHAR(50)
)
BEGIN
    DECLARE rata DECIMAL(5,2);

    SELECT AVG(nilai) INTO rata
    FROM nilai
    WHERE id_mahasiswa = p_id_mahasiswa;

    SET p_kategori = CASE
        WHEN rata >= 85 THEN 'A'
        WHEN rata >= 70 THEN 'B'
        ELSE 'Perlu Peningkatan'
    END;
END//

CREATE PROCEDURE hitung_total_nilai (
    IN p_id_mahasiswa INT,
    OUT p_total INT
)
BEGIN
    DECLARE selesai INT DEFAULT 0;
    DECLARE v_nilai INT;
    DECLARE cur CURSOR FOR
        SELECT nilai FROM nilai WHERE id_mahasiswa = p_id_mahasiswa;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET selesai = 1;

    SET p_total = 0;
    OPEN cur;

    loop_nilai: LOOP
        FETCH cur INTO v_nilai;
        IF selesai = 1 THEN
            LEAVE loop_nilai;
        END IF;
        SET p_total = p_total + v_nilai;
    END LOOP;

    CLOSE cur;
END//

CREATE TABLE log_nilai (
    id_log INT AUTO_INCREMENT PRIMARY KEY,
    id_mahasiswa INT,
    id_matakuliah INT,
    nilai INT,
    waktu TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TRIGGER before_insert_nilai
BEFORE INSERT ON nilai
FOR EACH ROW
BEGIN
    IF NEW.nilai < 0 OR NEW.nilai > 100 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Nilai harus antara 0 - 100';
    END IF;
END//

CREATE TRIGGER after_insert_nilai
AFTER INSERT ON nilai
FOR EACH ROW
BEGIN
    INSERT INTO log_nilai (id_mahasiswa, id_matakuliah, nilai)
    VALUES (NEW.id_mahasiswa, NEW.id_matakuliah, NEW.nilai);
END//

-- Update rata-rata mahasiswa
CREATE TRIGGER after_update_nilai
AFTER UPDATE ON nilai
FOR EACH ROW
BEGIN
    UPDATE mahasiswa
    SET rata_rata = (
        SELECT AVG(nilai)
        FROM nilai
        WHERE id_mahasiswa = NEW.id_mahasiswa
    )
    WHERE id_mahasiswa = NEW.id_mahasiswa;
END//

DELIMITER ;

CALL tambah_nilai(1, 2, 88);
CALL update_nilai(2, 1, 95);
CALL kategori_mahasiswa(1, @kategori);
SELECT @kategori;

CALL hitung_total_nilai(1, @total);
SELECT @total;

SELECT hitung_rata_rata(1);
SELECT * FROM mahasiswa;
SELECT * FROM nilai;
SELECT * FROM log_nilai;

DELIMITER //

DROP PROCEDURE IF EXISTS cek_kelulusan;
DELIMITER //

CREATE PROCEDURE cek_kelulusan(
    IN p_id_mahasiswa INT,
    OUT p_status VARCHAR(50)
)
BEGIN
    DECLARE rata_rata DECIMAL(5,2);

    SELECT AVG(nilai) INTO rata_rata
    FROM nilai
    WHERE id_mahasiswa = p_id_mahasiswa;

    IF rata_rata IS NULL THEN
        SET p_status = 'Mahasiswa tidak memiliki nilai';
    ELSEIF rata_rata >= 75 THEN
        SET p_status = 'Lulus';
    ELSE
        SET p_status = 'Tidak lulus';
    END IF;
END//

DELIMITER ;
CALL cek_kelulusan(1, @status);
SELECT @status;
USE mahasiswa;
DROP TRIGGER IF EXISTS before_delete_nilai;
DROP TRIGGER IF EXISTS after_delete_nilai;
DROP TRIGGER IF EXISTS after_insert_total_nilai;
DROP TRIGGER IF EXISTS after_update_total_nilai;
DROP TRIGGER IF EXISTS after_delete_total_nilai;
ALTER TABLE mahasiswa
ADD COLUMN total_nilai INT DEFAULT 0;
DELIMITER $$

CREATE TRIGGER before_delete_nilai
BEFORE DELETE ON nilai
FOR EACH ROW
BEGIN
    IF OLD.nilai < 50 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Nilai di bawah 50 tidak boleh dihapus';
    END IF;
END$$

DELIMITER ;
DELIMITER $$

CREATE TRIGGER after_delete_nilai
AFTER DELETE ON nilai
FOR EACH ROW
BEGIN
    INSERT INTO log_nilai (id_mahasiswa, id_matakuliah, nilai)
    VALUES (OLD.id_mahasiswa, OLD.id_matakuliah, OLD.nilai);
END$$

DELIMITER ;
DELIMITER $$

CREATE TRIGGER after_insert_total_nilai
AFTER INSERT ON nilai
FOR EACH ROW
BEGIN
    UPDATE mahasiswa
    SET total_nilai = (
        SELECT SUM(nilai)
        FROM nilai
        WHERE id_mahasiswa = NEW.id_mahasiswa
    )
    WHERE id_mahasiswa = NEW.id_mahasiswa;
END$$

DELIMITER ;
DELIMITER $$

CREATE TRIGGER after_update_total_nilai
AFTER UPDATE ON nilai
FOR EACH ROW
BEGIN
    UPDATE mahasiswa
    SET total_nilai = (
        SELECT SUM(nilai)
        FROM nilai
        WHERE id_mahasiswa = NEW.id_mahasiswa
    )
    WHERE id_mahasiswa = NEW.id_mahasiswa;
END$$

DELIMITER ;
DELIMITER $$

CREATE TRIGGER after_delete_total_nilai
AFTER DELETE ON nilai
FOR EACH ROW
BEGIN
    UPDATE mahasiswa
    SET total_nilai = (
        SELECT COALESCE(SUM(nilai), 0)
        FROM nilai
        WHERE id_mahasiswa = OLD.id_mahasiswa
    )
    WHERE id_mahasiswa = OLD.id_mahasiswa;
END$$

DELIMITER ;
INSERT INTO nilai (id_mahasiswa, id_matakuliah, nilai)
VALUES (1, 1, 90);

UPDATE nilai SET nilai = 95 WHERE id_mahasiswa = 1;

DELETE FROM nilai WHERE nilai < 50;

DELETE FROM nilai WHERE nilai >= 80;

SELECT * FROM mahasiswa;
SELECT * FROM log_nilai;
