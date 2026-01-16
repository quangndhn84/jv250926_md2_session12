create database JV250926_MD2_Session12;
use JV250926_MD2_Session12;
create table accounts(
    acc_id int primary key auto_increment,
    acc_name varchar(100) not null,
    acc_balance float,
    acc_created date,
    acc_status enum('active','inactive','locked')
);
create table funds_tranfer(
    funds_id int primary key auto_increment,
    from_acc int,
    foreign key (from_acc) references accounts(acc_id),
    to_acc int,
    foreign key (to_acc) references accounts(acc_id),
    amount float,
    funds_created date
);
create table transaction_log(
    trans_id int primary key auto_increment,
    acc_id int,
    foreign key (acc_id) references accounts(acc_id),
    current_balance float,
    new_balance float,
    log_created date
);
-- 1. Viết trigger chặn thêm mới các tài khoản có số dư <0
DELIMITER $$
create trigger tg_before_insert_acc before insert on accounts
for each row
BEGIN
    -- Dữ liệu thêm mới vào bảng account: NEW
    if NEW.acc_balance < 0 then
        -- Chặn không cho thêm vào bảng acc --> tạo ra 1 lỗi SQL làm dừng quá trình đẩy dữ liệu vào account
        signal sqlstate '45000'
        set message_text  = 'Số dư tài khoản không thể nhỏ hơn 0';
    end if;
end;
DELIMITER $$;
insert into accounts(acc_name, acc_balance, acc_created, acc_status)
values('Nguyễn Duy Quang',100,current_date,'active');
select * from accounts;
-- 2. Viết trigger ghi log sự biến đổi số dư của tài khoản
DELIMITER $$
create trigger tg_after_change_balance after update on accounts
for each row
BEGIN
    insert into transaction_log(acc_id, current_balance, new_balance, log_created)
    values(OLD.acc_id, OLD.acc_balance, NEW.acc_balance,current_date);
end;
DELIMITER $$;
update accounts
set acc_balance = 60
where acc_id = 1;
select * from accounts;
select * from transaction_log;
-- 3. Viết trigger cho phép cập nhật số dư tài khoản khi có 1 giao dịch xảy ra
/*
    - Thêm mới 1 giao dịch (funds_tranfers) thì viết trigger:
        + Trừ tiền tài khoản gửi
        + Cộng tiền tài khoản nhận
*/
DELIMITER $$
create trigger tg_after_funds_transfer after insert on funds_tranfer
for each row
BEGIN
    -- Trừ tiền tài khoản gửi
    update accounts
    set acc_balance = acc_balance - NEW.amount
    where acc_id = NEW.from_acc;
    -- Cộng tiền tài khoản nhận
    update accounts
    set acc_balance = acc_balance + NEW.amount
    where acc_id = NEW.to_acc;
end;
DELIMITER $$;
select * from accounts;
insert into funds_tranfer(from_acc, to_acc, amount, funds_created)
values(1,2,20,current_date);
/*
    Viết transaction chuyển khoản tài khoản
    - 1. Kiểm tra thông tin tài khoản gửi và nhận có chính xác không
    - 2. Kiểm tra số dư tài khoản có đủ để chuyển khoản không
    - 3. Thực hiện chuyển khoản
        + Trừ tiền tài khoản gửi
        + Tạo FT chuyển khoản
        + Cộng tiền tài khoản nhận
        + Ghi log giao dịch
    - Tạo chuyển khoản từ tài khoản 1 (Nguyễn Duy Quang)sang tài khoản 2 (NGuyễn Duy Quang) số tiền 80 đồng
*/
DELIMITER $$
create procedure funds_transfer_acc(
    from_acc_id int,
    from_acc_name varchar(100),
    to_acc_id int,
    to_acc_name varchar(100),
    funds_amount float
)
BEGIN
    declare cnt_acc int;
    declare balance float;
    declare from_balace float;
    declare to_balance float;
    -- Bắt đầu giao dịch
    START TRANSACTION ;
    -- Tắt chế độ tự động commit
    SET autocommit  = 0;
    -- Kiểm tra thông tin tài khoản gửi và nhận
    select count(a.acc_id) into cnt_acc
    from accounts a
    where (a.acc_id = from_acc_id and a.acc_name like from_acc_name) or (a.acc_id = to_acc_id and a.acc_name like to_acc_name);
    if cnt_acc = 2 then
        -- Thông tin tài khoản gửi và nhận chính xác --> kiểm tra số dư tài khoản gửi
        select a.acc_balance into balance from accounts a where a.acc_id = from_acc_id;
        if(balance < funds_amount) then
            -- không đủ số dư để chuyển khoản
            rollback ;
        else
            -- Trừ tiền tài khoản gửi
            select a.acc_balance into to_balance from accounts a where a.acc_id = from_acc_id;
            update accounts
            set acc_balance = acc_balance - funds_amount
            where acc_id = from_acc_id;
            insert into transaction_log(acc_id, current_balance, new_balance, log_created)
            values(from_acc_id,to_balance, to_balance - funds_amount, current_date);
            -- Tạo bút toán - giao dịch chuyển khoản
            insert into funds_tranfer(from_acc, to_acc, amount, funds_created)
            values(from_acc_id, to_acc_id, funds_amount, current_date);
            -- Cộng tiền tài khoản nhận
            select a.acc_balance into to_balance from accounts a where a.acc_id = to_acc_id;
            update accounts
            set acc_balance = acc_balance + funds_amount
            where acc_id = to_acc_id;
            insert into transaction_log(acc_id, current_balance, new_balance, log_created)
            values (to_acc_id, to_balance, to_balance+funds_amount, current_date);
            COMMIT;
        end if;
    else
        -- Thông tin tài khoản không chính xác
        rollback ;
    end if;
end;
DELIMITER $$;
select * from accounts;
select * from funds_tranfer;
select * from transaction_log;
call funds_transfer_acc(1,'Nguyễn Duy Quang',2,'Nguyễn Duy Quang',30);

