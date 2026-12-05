-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Хост: 127.0.0.1
-- Время создания: Дек 05 2026 г., 08:56
-- Версия сервера: 10.4.28-MariaDB
-- Версия PHP: 8.2.4

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- База данных: `dance_school`
--

DELIMITER $$
--
-- Процедуры
--
CREATE DEFINER=`root`@`localhost` PROCEDURE `backup_clients_cursor` ()   BEGIN
    DECLARE v_done INT DEFAULT FALSE;
    -- Переменные под каждый столбец таблицы clients
    DECLARE v_id CHAR(6);
    DECLARE v_name VARCHAR(150);
    DECLARE v_phone VARCHAR(25);
    DECLARE v_bdate DATE;
    DECLARE v_level VARCHAR(10);
    -- Объявляем сам курсор для выборки всех записей из таблицы клиентов
    DECLARE cur_clients CURSOR FOR
        SELECT client_id, full_name, phone, birth_date, level_code FROM clients;
    -- Обработчик ситуации, когда строки в выборке закончились (устанавливает флаг в TRUE)
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;
    -- Открываем курсор перед началом чтения
    OPEN cur_clients;
    -- Запускаем цикл построчного обхода выборки
    read_loop: LOOP
        -- Считываем очередную строку из курсора в локальные переменные
        FETCH cur_clients INTO v_id, v_name, v_phone, v_bdate, v_level;
        -- Если достигнут конец выборки, выходим из цикла
        IF v_done THEN
            LEAVE read_loop;
        END IF;
        -- Записываем текущую строку в резервную таблицу с меткой времени
        INSERT INTO clients_backup (client_id, full_name, phone, birth_date, level_code, backup_date)
        VALUES (v_id, v_name, v_phone, v_bdate, v_level, NOW());
    END LOOP;
    -- Закрываем курсор и освобождаем ресурсы памяти
    CLOSE cur_clients;
    -- Выводим результат резервного копирования
    SELECT * FROM clients_backup;
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `backup_tariffs_cursor` ()   BEGIN
    DECLARE v_done INT DEFAULT FALSE;
    -- Локальные переменные для хранения полей таблицы тарифов
    DECLARE v_code VARCHAR(10);
    DECLARE v_name VARCHAR(100);
    DECLARE v_price DECIMAL(10,2);
    -- Объявляем курсор для чтения всех тарифов
    DECLARE cur_tariffs CURSOR FOR
        SELECT tariff_code, tariff_name, price FROM tariffs;
    -- Обработчик окончания данных в курсоре
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;
    -- Открываем курсор
    OPEN cur_tariffs;
    -- Запускаем цикл обхода строк
    read_loop: LOOP
        -- Извлекаем данные текущей строки тарифа в переменные
        FETCH cur_tariffs INTO v_code, v_name, v_price;
        -- Прерываем цикл, если строки закончились
        IF v_done THEN
            LEAVE read_loop;
        END IF;
        -- Копируем текущую запись тарифа в таблицу резервных копий
        INSERT INTO tariffs_backup (tariff_code, tariff_name, price, backup_date)
        VALUES (v_code, v_name, v_price, NOW());
    END LOOP;
    -- Закрываем курсор
    CLOSE cur_tariffs;
    -- Отображаем содержимое резервной таблицы тарифов
    SELECT * FROM tariffs_backup;
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `get_client_history` (IN `p_client_id` CHAR(6))   BEGIN
    -- Формируем выборку с историей посещений выбранного клиента
    SELECT 
        clients.full_name AS client_name,          -- ФИО клиента
        subscriptions.subscription_no,             -- Номер абонемента
        directions.direction_name,                 -- Название танцевального направления
        lesson_visits.lesson_date                  -- Дата посещения занятия
    FROM clients
    -- Присоединяем таблицу абонементов по коду клиента
    JOIN subscriptions ON clients.client_id = subscriptions.client_id
    -- Присоединяем таблицу посещений по номеру абонемента
    JOIN lesson_visits ON subscriptions.subscription_no = lesson_visits.subscription_no
    -- Присоединяем справочник направлений по коду направления
    JOIN directions ON lesson_visits.direction_code = directions.direction_code
    -- Фильтруем записи по переданному идентификатору клиента
    WHERE clients.client_id = p_client_id
    -- Сортируем посещения в хронологическом порядке
    ORDER BY lesson_visits.lesson_date;
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `save_tariff_statistics` ()   BEGIN
    -- Объявляем локальные переменные, куда временно кладутся расчеты
    -- Переменная для суммы цен
    DECLARE v_sum DECIMAL(10,2);
    -- Переменная для средней цены
    DECLARE v_avg DECIMAL(10,2);
    -- Переменная для максимальной цены
    DECLARE v_max DECIMAL(10,2);
    -- Переменная для минимальной цены
    DECLARE v_min DECIMAL(10,2);
    -- Считаем статистику по столбцу price и кладем значения в переменные через INTO
    SELECT 
        SUM(price), -- Вычисляем общую сумму цен
        AVG(price), -- Вычисляем среднее арифметическое цен
        MAX(price), -- Находим максимальную цену
        MIN(price)  -- Находим минимальную цену
    INTO 
        v_sum,      
        v_avg,      
        v_max,      
        v_min       
    -- Указываем таблицу тарифов как источник данных
    FROM tariffs;
    -- Вставляем новую строку с текущей датой (CURDATE) в новую таблицу
    INSERT INTO tariff_statistics (report_date, total_sum, avg_price, max_price, min_price)
    VALUES (CURDATE(), v_sum, v_avg, v_max, v_min);
    -- Выводим содержимое таблицы статистики, чтобы сразу увидеть результат работы
    SELECT * FROM tariff_statistics;
-- Конец процедуры
END$$

--
-- Функции
--
CREATE DEFINER=`root`@`localhost` FUNCTION `count_clients_by_level` (`p_level_code` VARCHAR(10)) RETURNS INT(11) READS SQL DATA BEGIN
    -- Объявляем локальную переменную для подсчета клиентов
    DECLARE v_clients_count INT DEFAULT 0;
    -- Подсчитываем число клиентов с заданным кодом уровня и сохраняем в переменную
    SELECT COUNT(*)
    INTO v_clients_count
    FROM clients
    WHERE level_code = p_level_code;
    -- Возвращаем итоговое количество клиентов
    RETURN v_clients_count;
END$$

CREATE DEFINER=`root`@`localhost` FUNCTION `count_visits_by_direction` (`p_dir_code` VARCHAR(10)) RETURNS INT(11) READS SQL DATA BEGIN
    -- Объявляеем переменную для хранения результата 
    DECLARE v_visits_count INT DEFAULT 0;
    -- Считаем строки, подходящие под условие, и записываем в переменную
    SELECT COUNT(*)
    INTO v_visits_count
    FROM lesson_visits
    WHERE direction_code = p_dir_code;
    -- Возвращаем значение из функции
    RETURN v_visits_count;
END$$

DELIMITER ;

-- --------------------------------------------------------

--
-- Структура таблицы `clean_sales_analytics`
--

CREATE TABLE `clean_sales_analytics` (
  `clean_id` int(11) NOT NULL,
  `sale_id` varchar(10) NOT NULL,
  `client_name` varchar(150) NOT NULL,
  `phone` varchar(30) NOT NULL,
  `direction_name` varchar(100) NOT NULL,
  `sale_date` date NOT NULL,
  `amount` decimal(10,2) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `clean_sales_analytics`
--

INSERT INTO `clean_sales_analytics` (`clean_id`, `sale_id`, `client_name`, `phone`, `direction_name`, `sale_date`, `amount`) VALUES
(1, 'S-101', 'Смирнова Елена Андреевна', '+7 (900) 111-22-33', 'Бальные танцы', '2026-09-01', 4000.00),
(2, 'S-102', 'Кузнецов Артем Игоревич', '+7 (900) 222-22-22', 'Современные танцы', '2026-09-05', 10500.00),
(3, 'S-103', 'Попова Дарья Сергеевна', 'Не указан', 'Растяжка', '2026-09-10', 700.00),
(4, 'S-104', 'Волков Максим Олегович', '+7 (900) 444-44-44', 'Бальные танцы', '2026-09-12', 4000.00),
(5, 'S-105', 'Морозова Алина Павловна', '+7 (900) 555-55-55', 'Растяжка', '2026-10-01', 10500.00),
(6, 'S-106', 'Новикова Анна Викторовна', '+7 (900) 666-66-66', 'Современные танцы', '2026-10-03', 4000.00),
(7, 'S-107', 'Соколов Игорь Денисович', '+7 (900) 777-77-77', 'Бальные танцы', '2026-10-05', 700.00),
(9, 'S-109', 'Козлов Дмитрий Андреевич', '+7 (900) 123-45-67', 'Растяжка', '2026-10-10', 4000.00),
(10, 'S-110', 'Васильева Мария Ивановна', '+7 (900) 234-56-78', 'Бальные танцы', '2026-10-12', 10500.00),
(11, 'S-111', 'Петров Сергей Николаевич', '+7 (900) 345-67-89', 'Современные танцы', '2026-10-15', 4000.00),
(12, 'S-113', 'Михайлов Алексей Олегович', '+7 (900) 567-89-01', 'Бальные танцы', '2026-10-20', 4000.00),
(13, 'S-114', 'Николаева Татьяна Владимировна', '+7 (900) 678-90-12', 'Современные танцы', '2026-10-22', 10500.00),
(14, 'S-115', 'Захаров Павел Дмитриевич', '+7 (900) 789-01-23', 'Растяжка', '2026-10-25', 700.00),
(15, 'S-116', 'Борисова Светлана Игоревна', 'Не указан', 'Бальные танцы', '2026-10-28', 4000.00),
(16, 'S-117', 'Григорьев Роман Сергеевич', '+7 (900) 890-12-34', 'Современные танцы', '2026-11-01', 4000.00),
(17, 'S-118', 'Романова Юлия Андреевна', '+7 (900) 901-23-45', 'Растяжка', '2026-11-03', 10500.00),
(19, 'S-120', 'Егорова Ксения Алексеевна', '+7 (900) 112-23-34', 'Современные танцы', '2026-11-08', 4000.00),
(20, 'S-121', 'Тарасов Никита Олегович', '+7 (900) 223-34-45', 'Растяжка', '2026-11-10', 4000.00),
(21, 'S-122', 'Белова Виктория Павловна', '+7 (900) 334-45-56', 'Бальные танцы', '2026-11-12', 10500.00),
(22, 'S-123', 'Комаров Артур Русланович', '+7 (900) 445-56-67', 'Современные танцы', '2026-11-15', 700.00);

-- --------------------------------------------------------

--
-- Структура таблицы `clients`
--

CREATE TABLE `clients` (
  `client_id` char(6) NOT NULL,
  `full_name` varchar(150) NOT NULL,
  `phone` varchar(25) NOT NULL,
  `birth_date` date DEFAULT NULL,
  `level_code` varchar(10) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `clients`
--

INSERT INTO `clients` (`client_id`, `full_name`, `phone`, `birth_date`, `level_code`) VALUES
('000001', 'Смирнова Елена Андреевна', '+7 (900) 111-22-33', '2002-04-15', 'LV-01'),
('000002', 'Кузнецов Артем Игоревич', '+7 (900) 222-22-22', '1999-08-21', 'LV-02'),
('000003', 'Попова Дарья Сергеевна', '+7 (900) 333-33-33', '2005-02-10', 'LV-01'),
('000004', 'Волков Максим Олегович', '+7 (900) 444-44-44', '1997-11-03', 'LV-03'),
('000005', 'Морозова Алина Павловна', '+7 (900) 555-55-55', '2001-06-27', 'LV-02');

-- --------------------------------------------------------

--
-- Структура таблицы `clients_backup`
--

CREATE TABLE `clients_backup` (
  `backup_id` int(11) NOT NULL,
  `client_id` char(6) NOT NULL,
  `full_name` varchar(150) NOT NULL,
  `phone` varchar(25) NOT NULL,
  `birth_date` date DEFAULT NULL,
  `level_code` varchar(10) NOT NULL,
  `backup_date` datetime NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `clients_backup`
--

INSERT INTO `clients_backup` (`backup_id`, `client_id`, `full_name`, `phone`, `birth_date`, `level_code`, `backup_date`) VALUES
(1, '000001', 'Смирнова Елена Андреевна', '+7 (900) 111-22-33', '2002-04-15', 'LV-01', '2026-12-05 12:54:38'),
(2, '000002', 'Кузнецов Артем Игоревич', '+7 (900) 222-22-22', '1999-08-21', 'LV-02', '2026-12-05 12:54:38'),
(3, '000003', 'Попова Дарья Сергеевна', '+7 (900) 333-33-33', '2005-02-10', 'LV-01', '2026-12-05 12:54:38'),
(4, '000004', 'Волков Максим Олегович', '+7 (900) 444-44-44', '1997-11-03', 'LV-03', '2026-12-05 12:54:38'),
(5, '000005', 'Морозова Алина Павловна', '+7 (900) 555-55-55', '2001-06-27', 'LV-02', '2026-12-05 12:54:38');

-- --------------------------------------------------------

--
-- Структура таблицы `directions`
--

CREATE TABLE `directions` (
  `direction_code` varchar(10) NOT NULL,
  `direction_name` varchar(100) NOT NULL,
  `trainer_id` varchar(10) NOT NULL,
  `hall_no` varchar(10) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `directions`
--

INSERT INTO `directions` (`direction_code`, `direction_name`, `trainer_id`, `hall_no`) VALUES
('DR-01', 'Бальные танцы', 'TCH-001', 'H-01'),
('DR-02', 'Растяжка', 'TCH-003', 'H-02'),
('DR-03', 'Современные танцы', 'TCH-002', 'H-03');

-- --------------------------------------------------------

--
-- Структура таблицы `direction_visit_counters`
--

CREATE TABLE `direction_visit_counters` (
  `direction_code` varchar(10) NOT NULL,
  `total_visits` int(11) NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `direction_visit_counters`
--

INSERT INTO `direction_visit_counters` (`direction_code`, `total_visits`) VALUES
('DR-01', 5),
('DR-02', 4),
('DR-03', 3);

-- --------------------------------------------------------

--
-- Структура таблицы `halls`
--

CREATE TABLE `halls` (
  `hall_no` varchar(10) NOT NULL,
  `max_capacity` int(11) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `halls`
--

INSERT INTO `halls` (`hall_no`, `max_capacity`) VALUES
('H-01', 15),
('H-02', 12),
('H-03', 20);

-- --------------------------------------------------------

--
-- Структура таблицы `lesson_visits`
--

CREATE TABLE `lesson_visits` (
  `subscription_no` varchar(12) NOT NULL,
  `direction_code` varchar(10) NOT NULL,
  `lesson_date` date NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `lesson_visits`
--

INSERT INTO `lesson_visits` (`subscription_no`, `direction_code`, `lesson_date`) VALUES
('AB-00001', 'DR-01', '2026-09-02'),
('AB-00001', 'DR-01', '2026-09-04'),
('AB-00001', 'DR-02', '2026-09-06'),
('AB-00002', 'DR-03', '2026-09-06'),
('AB-00002', 'DR-03', '2026-09-08'),
('AB-00003', 'DR-01', '2026-10-20'),
('AB-00003', 'DR-02', '2026-09-11'),
('AB-00004', 'DR-01', '2026-09-13'),
('AB-00004', 'DR-03', '2026-09-15'),
('AB-00005', 'DR-02', '2026-10-02'),
('AB-00005', 'DR-02', '2026-10-04'),
('AB-00006', 'DR-01', '2026-10-16');

--
-- Триггеры `lesson_visits`
--
DELIMITER $$
CREATE TRIGGER `trg_after_visit_delete` AFTER DELETE ON `lesson_visits` FOR EACH ROW BEGIN
    -- Уменьшаем счетчик посещений на 1 для направления из удаленной строки (OLD)
    UPDATE direction_visit_counters
    SET total_visits = total_visits - 1
    WHERE direction_code = OLD.direction_code;
END
$$
DELIMITER ;
DELIMITER $$
CREATE TRIGGER `trg_after_visit_insert` AFTER INSERT ON `lesson_visits` FOR EACH ROW BEGIN
    -- Увеличиваем счетчик посещений на 1 для направления из добавленной строки (NEW)
    UPDATE direction_visit_counters
    SET total_visits = total_visits + 1
    WHERE direction_code = NEW.direction_code;
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Дублирующая структура для представления `popular_directions`
-- (См. Ниже фактическое представление)
--
CREATE TABLE `popular_directions` (
`direction_code` varchar(10)
,`direction_name` varchar(100)
,`visits_count` bigint(21)
);

-- --------------------------------------------------------

--
-- Структура таблицы `price_audit_log`
--

CREATE TABLE `price_audit_log` (
  `log_id` int(11) NOT NULL,
  `tariff_code` varchar(10) NOT NULL,
  `old_price` decimal(10,2) DEFAULT NULL,
  `new_price` decimal(10,2) DEFAULT NULL,
  `changed_at` datetime NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Структура таблицы `raw_sales_import`
--

CREATE TABLE `raw_sales_import` (
  `sale_id` varchar(10) DEFAULT NULL,
  `client_name` varchar(150) DEFAULT NULL,
  `phone` varchar(30) DEFAULT NULL,
  `direction_raw` varchar(100) DEFAULT NULL,
  `sale_date_str` varchar(20) DEFAULT NULL,
  `amount_str` varchar(30) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `raw_sales_import`
--

INSERT INTO `raw_sales_import` (`sale_id`, `client_name`, `phone`, `direction_raw`, `sale_date_str`, `amount_str`) VALUES
('S-101', 'Смирнова Елена Андреевна', '+7 (900) 111-22-33', 'Бальные танцы', '01.09.2026', '4 000.00 руб.'),
('S-102', 'Кузнецов Артем Игоревич', '+7 (900) 222-22-22', 'Современные танцы', '05.09.2026', '10 500.00 руб.'),
('S-103', 'Попова Дарья Сергеевна', NULL, 'растяжка', '10.09.2026', '700.00 руб.'),
('S-104', 'Волков Максим Олегович', '+7 (900) 444-44-44', 'бальные', '12.09.2026', '4000.00'),
('S-105', 'Морозова Алина Павловна', '+7 (900) 555-55-55', 'РАСТЯЖКА', '01.10.2026', '10 500.00 руб.'),
('S-105', 'Морозова Алина Павловна', '+7 (900) 555-55-55', 'РАСТЯЖКА', '01.10.2026', '10 500.00 руб.'),
('S-106', 'Новикова Анна Викторовна', '+7 (900) 666-66-66', 'современные', '03.10.2026', '4 000.00 руб.'),
('S-107', 'Соколов Игорь Денисович', '+7 (900) 777-77-77', 'Бальные танцы', '05.10.2026', '700.00 руб.'),
('S-108', 'Лебедева Ольга Сергеевна', '+7 (900) 888-88-88', 'Современные танцы', '08.10.2026', '95 000.00 руб.'),
('S-109', 'Козлов Дмитрий Андреевич', '+7 (900) 123-45-67', 'растяжка', '10.10.2026', '4000.00'),
('S-110', 'Васильева Мария Ивановна', '+7 (900) 234-56-78', 'бальные танцы', '12.10.2026', '10 500.00 руб.'),
('S-111', 'Петров Сергей Николаевич', '+7 (900) 345-67-89', 'Современные', '15.10.2026', '4 000.00 руб.'),
('S-112', 'Федорова Екатерина Павловна', '+7 (900) 456-78-90', 'Растяжка', '18.10.2026', NULL),
('S-113', 'Михайлов Алексей Олегович', '+7 (900) 567-89-01', 'Бальные танцы', '20.10.2026', '4000.00'),
('S-114', 'Николаева Татьяна Владимировна', '+7 (900) 678-90-12', 'современные танцы', '22.10.2026', '10 500.00 руб.'),
('S-115', 'Захаров Павел Дмитриевич', '+7 (900) 789-01-23', 'Растяжка', '25.10.2026', '700.00 руб.'),
('S-116', 'Борисова Светлана Игоревна', NULL, 'бальные', '28.10.2026', '4 000.00 руб.'),
('S-117', 'Григорьев Роман Сергеевич', '+7 (900) 890-12-34', 'Современные танцы', '01.11.2026', '4000.00'),
('S-118', 'Романова Юлия Андреевна', '+7 (900) 901-23-45', 'РАСТЯЖКА', '03.11.2026', '10 500.00 руб.'),
('S-119', 'Орлов Денис Максимович', '+7 (900) 012-34-56', 'Бальные танцы', '05.11.2026', '50.00 руб.'),
('S-120', 'Егорова Ксения Алексеевна', '+7 (900) 112-23-34', 'современные', '08.11.2026', '4 000.00 руб.'),
('S-121', 'Тарасов Никита Олегович', '+7 (900) 223-34-45', 'Растяжка', '10.11.2026', '4000.00'),
('S-122', 'Белова Виктория Павловна', '+7 (900) 334-45-56', 'Бальные танцы', '12.11.2026', '10 500.00 руб.'),
('S-123', 'Комаров Артур Русланович', '+7 (900) 445-56-67', 'Современные танцы', '15.11.2026', '700.00 руб.');

-- --------------------------------------------------------

--
-- Структура таблицы `subscriptions`
--

CREATE TABLE `subscriptions` (
  `subscription_no` varchar(12) NOT NULL,
  `client_id` char(6) NOT NULL,
  `tariff_code` varchar(10) NOT NULL,
  `activation_date` date NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `subscriptions`
--

INSERT INTO `subscriptions` (`subscription_no`, `client_id`, `tariff_code`, `activation_date`) VALUES
('AB-00001', '000001', 'TR-02', '2026-09-01'),
('AB-00002', '000002', 'TR-03', '2026-09-05'),
('AB-00003', '000003', 'TR-01', '2026-09-10'),
('AB-00004', '000004', 'TR-02', '2026-09-12'),
('AB-00005', '000005', 'TR-03', '2026-10-01'),
('AB-00006', '000001', 'TR-01', '2026-10-15');

-- --------------------------------------------------------

--
-- Структура таблицы `tariffs`
--

CREATE TABLE `tariffs` (
  `tariff_code` varchar(10) NOT NULL,
  `tariff_name` varchar(100) NOT NULL,
  `price` decimal(10,2) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `tariffs`
--

INSERT INTO `tariffs` (`tariff_code`, `tariff_name`, `price`) VALUES
('TR-01', 'Разовое занятие', 700.00),
('TR-02', '8 занятий на 1 месяц', 4000.00),
('TR-03', 'Безлимит на 3 месяца', 10500.00);

--
-- Триггеры `tariffs`
--
DELIMITER $$
CREATE TRIGGER `trg_after_tariff_update` AFTER UPDATE ON `tariffs` FOR EACH ROW BEGIN
    -- Проверяем, действительно ли изменилась цена тарифа
    IF OLD.price <> NEW.price THEN
        -- Записываем в журнал код тарифа, старую цену, новую цену и текущее время
        INSERT INTO price_audit_log (tariff_code, old_price, new_price, changed_at)
        VALUES (NEW.tariff_code, OLD.price, NEW.price, NOW());
    END IF;
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Структура таблицы `tariffs_backup`
--

CREATE TABLE `tariffs_backup` (
  `backup_id` int(11) NOT NULL,
  `tariff_code` varchar(10) NOT NULL,
  `tariff_name` varchar(100) NOT NULL,
  `price` decimal(10,2) NOT NULL,
  `backup_date` datetime NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `tariffs_backup`
--

INSERT INTO `tariffs_backup` (`backup_id`, `tariff_code`, `tariff_name`, `price`, `backup_date`) VALUES
(1, 'TR-01', 'Разовое занятие', 700.00, '2026-12-05 12:54:38'),
(2, 'TR-02', '8 занятий на 1 месяц', 4000.00, '2026-12-05 12:54:38'),
(3, 'TR-03', 'Безлимит на 3 месяца', 10500.00, '2026-12-05 12:54:38');

-- --------------------------------------------------------

--
-- Структура таблицы `tariff_statistics`
--

CREATE TABLE `tariff_statistics` (
  `stat_id` int(11) NOT NULL,
  `report_date` date NOT NULL COMMENT 'Дата формирования статистики',
  `total_sum` decimal(10,2) NOT NULL COMMENT 'Сумма всех тарифов',
  `avg_price` decimal(10,2) NOT NULL COMMENT 'Средняя стоимость тарифа',
  `max_price` decimal(10,2) NOT NULL COMMENT 'Максимальная цена',
  `min_price` decimal(10,2) NOT NULL COMMENT 'Минимальная цена'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `tariff_statistics`
--

INSERT INTO `tariff_statistics` (`stat_id`, `report_date`, `total_sum`, `avg_price`, `max_price`, `min_price`) VALUES
(1, '2026-12-05', 15200.00, 5066.67, 10500.00, 700.00);

-- --------------------------------------------------------

--
-- Структура таблицы `trainers`
--

CREATE TABLE `trainers` (
  `trainer_id` varchar(10) NOT NULL,
  `full_name` varchar(150) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `trainers`
--

INSERT INTO `trainers` (`trainer_id`, `full_name`) VALUES
('TCH-001', 'Иванова Мария Сергеевна'),
('TCH-002', 'Петров Алексей Андреевич'),
('TCH-003', 'Соколова Анна Дмитриевна');

-- --------------------------------------------------------

--
-- Структура таблицы `training_levels`
--

CREATE TABLE `training_levels` (
  `level_code` varchar(10) NOT NULL,
  `level_name` varchar(50) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `training_levels`
--

INSERT INTO `training_levels` (`level_code`, `level_name`) VALUES
('LV-01', 'Начинающий'),
('LV-02', 'Продолжающий'),
('LV-03', 'Профессионал');

-- --------------------------------------------------------

--
-- Структура для представления `popular_directions`
--
DROP TABLE IF EXISTS `popular_directions`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `popular_directions`  AS SELECT `directions`.`direction_code` AS `direction_code`, `directions`.`direction_name` AS `direction_name`, count(`lesson_visits`.`subscription_no`) AS `visits_count` FROM (`directions` left join `lesson_visits` on(`directions`.`direction_code` = `lesson_visits`.`direction_code`)) GROUP BY `directions`.`direction_code`, `directions`.`direction_name` ;

--
-- Индексы сохранённых таблиц
--

--
-- Индексы таблицы `clean_sales_analytics`
--
ALTER TABLE `clean_sales_analytics`
  ADD PRIMARY KEY (`clean_id`);

--
-- Индексы таблицы `clients`
--
ALTER TABLE `clients`
  ADD PRIMARY KEY (`client_id`),
  ADD KEY `fk_clients_level` (`level_code`),
  ADD KEY `idx_clients_full_name` (`full_name`);

--
-- Индексы таблицы `clients_backup`
--
ALTER TABLE `clients_backup`
  ADD PRIMARY KEY (`backup_id`);

--
-- Индексы таблицы `directions`
--
ALTER TABLE `directions`
  ADD PRIMARY KEY (`direction_code`),
  ADD KEY `fk_directions_trainer` (`trainer_id`),
  ADD KEY `fk_directions_hall` (`hall_no`);

--
-- Индексы таблицы `direction_visit_counters`
--
ALTER TABLE `direction_visit_counters`
  ADD PRIMARY KEY (`direction_code`);

--
-- Индексы таблицы `halls`
--
ALTER TABLE `halls`
  ADD PRIMARY KEY (`hall_no`);

--
-- Индексы таблицы `lesson_visits`
--
ALTER TABLE `lesson_visits`
  ADD PRIMARY KEY (`subscription_no`,`direction_code`,`lesson_date`),
  ADD KEY `fk_visits_direction` (`direction_code`),
  ADD KEY `idx_visits_lesson_date` (`lesson_date`);

--
-- Индексы таблицы `price_audit_log`
--
ALTER TABLE `price_audit_log`
  ADD PRIMARY KEY (`log_id`);

--
-- Индексы таблицы `subscriptions`
--
ALTER TABLE `subscriptions`
  ADD PRIMARY KEY (`subscription_no`),
  ADD KEY `fk_subscriptions_client` (`client_id`),
  ADD KEY `fk_subscriptions_tariff` (`tariff_code`);

--
-- Индексы таблицы `tariffs`
--
ALTER TABLE `tariffs`
  ADD PRIMARY KEY (`tariff_code`);

--
-- Индексы таблицы `tariffs_backup`
--
ALTER TABLE `tariffs_backup`
  ADD PRIMARY KEY (`backup_id`);

--
-- Индексы таблицы `tariff_statistics`
--
ALTER TABLE `tariff_statistics`
  ADD PRIMARY KEY (`stat_id`);

--
-- Индексы таблицы `trainers`
--
ALTER TABLE `trainers`
  ADD PRIMARY KEY (`trainer_id`);

--
-- Индексы таблицы `training_levels`
--
ALTER TABLE `training_levels`
  ADD PRIMARY KEY (`level_code`);

--
-- AUTO_INCREMENT для сохранённых таблиц
--

--
-- AUTO_INCREMENT для таблицы `clean_sales_analytics`
--
ALTER TABLE `clean_sales_analytics`
  MODIFY `clean_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=32;

--
-- AUTO_INCREMENT для таблицы `clients_backup`
--
ALTER TABLE `clients_backup`
  MODIFY `backup_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=6;

--
-- AUTO_INCREMENT для таблицы `price_audit_log`
--
ALTER TABLE `price_audit_log`
  MODIFY `log_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT для таблицы `tariffs_backup`
--
ALTER TABLE `tariffs_backup`
  MODIFY `backup_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT для таблицы `tariff_statistics`
--
ALTER TABLE `tariff_statistics`
  MODIFY `stat_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- Ограничения внешнего ключа сохраненных таблиц
--

--
-- Ограничения внешнего ключа таблицы `clients`
--
ALTER TABLE `clients`
  ADD CONSTRAINT `fk_clients_level` FOREIGN KEY (`level_code`) REFERENCES `training_levels` (`level_code`) ON UPDATE CASCADE;

--
-- Ограничения внешнего ключа таблицы `directions`
--
ALTER TABLE `directions`
  ADD CONSTRAINT `fk_directions_hall` FOREIGN KEY (`hall_no`) REFERENCES `halls` (`hall_no`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_directions_trainer` FOREIGN KEY (`trainer_id`) REFERENCES `trainers` (`trainer_id`) ON UPDATE CASCADE;

--
-- Ограничения внешнего ключа таблицы `direction_visit_counters`
--
ALTER TABLE `direction_visit_counters`
  ADD CONSTRAINT `fk_counter_direction` FOREIGN KEY (`direction_code`) REFERENCES `directions` (`direction_code`) ON DELETE CASCADE ON UPDATE CASCADE;

--
-- Ограничения внешнего ключа таблицы `lesson_visits`
--
ALTER TABLE `lesson_visits`
  ADD CONSTRAINT `fk_visits_direction` FOREIGN KEY (`direction_code`) REFERENCES `directions` (`direction_code`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_visits_subscription` FOREIGN KEY (`subscription_no`) REFERENCES `subscriptions` (`subscription_no`) ON UPDATE CASCADE;

--
-- Ограничения внешнего ключа таблицы `subscriptions`
--
ALTER TABLE `subscriptions`
  ADD CONSTRAINT `fk_subscriptions_client` FOREIGN KEY (`client_id`) REFERENCES `clients` (`client_id`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_subscriptions_tariff` FOREIGN KEY (`tariff_code`) REFERENCES `tariffs` (`tariff_code`) ON UPDATE CASCADE;
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
