/* MODULE KIỂM SOÁT TRÙNG LỊCH (ANTI DOUBLE-BOOKING) */

-- 1. Tạo bảng mẫu để chạy code
CREATE TABLE IF NOT EXISTS Appointments (
    AppointmentID INT AUTO_INCREMENT PRIMARY KEY,
    DoctorID INT NOT NULL,
    AppointmentTime DATETIME NOT NULL,
    Status NVARCHAR(50) DEFAULT 'Pending' -- 'Pending', 'Completed', 'Cancelled'
);

DELIMITER //

-- 2. Trigger cho thao tác THÊM MỚI (INSERT)
CREATE TRIGGER trg_Check_DoubleBooking_Insert
BEFORE INSERT ON Appointments
FOR EACH ROW
BEGIN
    -- Kiểm tra xem có ca khám nào của cùng bác sĩ tại cùng khung giờ mà chưa bị hủy không
    IF EXISTS (
        SELECT 1 FROM Appointments 
        WHERE DoctorID = NEW.DoctorID 
          AND AppointmentTime = NEW.AppointmentTime
          AND Status <> 'Cancelled'
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: Bác sĩ đã có lịch hẹn vào khung giờ này';
    END IF;
END //

-- 3. Trigger cho thao tác DỜI LỊCH / CẬP NHẬT (UPDATE)
CREATE TRIGGER trg_Check_DoubleBooking_Update
BEFORE UPDATE ON Appointments
FOR EACH ROW
BEGIN
    -- Chỉ kiểm tra nếu bác sĩ hoặc khung giờ bị thay đổi, hoặc trạng thái chuyển từ Cancelled sang Pending
    -- Ngoại lệ 2: Thêm "AppointmentID <> NEW.AppointmentID" để không tự check với chính nó
    IF EXISTS (
        SELECT 1 FROM Appointments 
        WHERE DoctorID = NEW.DoctorID 
          AND AppointmentTime = NEW.AppointmentTime
          AND Status <> 'Cancelled'
          AND AppointmentID <> NEW.AppointmentID
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: Bác sĩ đã có lịch hẹn vào khung giờ này';
    END IF;
END //

DELIMITER ; 

-- Chuẩn bị: Thêm 1 bác sĩ (ID=101) có lịch lúc 8:00 sáng mai
INSERT INTO Appointments (DoctorID, AppointmentTime, Status) 
VALUES (101, '2026-05-16 08:00:00', 'Pending');

-- Kịch bản 1: Lịch mới vào khung giờ hoàn toàn trống (9:00 sáng)
-- Kết quả: THÀNH CÔNG
INSERT INTO Appointments (DoctorID, AppointmentTime, Status) 
VALUES (101, '2026-05-16 09:00:00', 'Pending');

-- Kịch bản 2: Lịch mới trùng giờ với ca đang 'Pending' (8:00 sáng)
-- Kết quả: THẤT BẠI - Báo lỗi "Bác sĩ đã có lịch hẹn..."
INSERT INTO Appointments (DoctorID, AppointmentTime, Status) 
VALUES (101, '2026-05-16 08:00:00', 'Pending');

-- Kịch bản 3: Lịch mới trùng giờ với một ca đã bị 'Cancelled'
-- Bước a: Hủy ca lúc 8:00
UPDATE Appointments SET Status = 'Cancelled' WHERE AppointmentTime = '2026-05-16 08:00:00';
-- Bước b: Xếp lịch mới vào đúng 8:00
-- Kết quả: THÀNH CÔNG (Vì ca cũ đã bị hủy)
INSERT INTO Appointments (DoctorID, AppointmentTime, Status) 
VALUES (101, '2026-05-16 08:00:00', 'Pending');

-- Kịch bản 4: Cập nhật trạng thái chính ca đó (Ngoại lệ 2)
-- Giả sử ca ID = 1 đang là 'Pending', giờ chuyển sang 'Completed'
-- Kết quả: THÀNH CÔNG (Không bị nhận nhầm là trùng với chính mình)
UPDATE Appointments SET Status = 'Completed' WHERE AppointmentID = 1;