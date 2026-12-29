-- ============================================
-- SetupDatabase.sql
-- Builds the whole ecommerce database in one run:
--   1. tables (starter tables plus review and comment)
--   2. sample data (all member passwords are Password1!)
--   3. functions and stored procedures
-- Run it in the Query Tool of an EMPTY database named ecommerce.
-- It drops and recreates every table, so any existing data is lost.
-- ============================================

-- ############################################
-- PART 1: TABLES
-- ############################################

-- ============================================
-- CREATE DATABASE (run separately in psql)
-- ============================================
-- CREATE DATABASE ecommerce;

-- ============================================
-- DROP EXISTING TABLES (for clean setup)
-- ============================================

-- new tables are dropped first because they depend on the tables below
DROP TABLE IF EXISTS public.comment CASCADE;
DROP TABLE IF EXISTS public.review CASCADE;
DROP TABLE IF EXISTS public.sale_order_item CASCADE;
DROP TABLE IF EXISTS public.sale_order CASCADE;
DROP TABLE IF EXISTS public.member CASCADE;
DROP TABLE IF EXISTS public.member_role CASCADE;
DROP TABLE IF EXISTS public.product CASCADE;

-- ============================================
-- CREATE TABLES (Pre-existing schema)
-- ============================================

CREATE TABLE public.member_role (
    id SERIAL PRIMARY KEY,
    name CHARACTER VARYING(25)
);

CREATE TABLE public.member (
    id SERIAL PRIMARY KEY,
    username CHARACTER VARYING(50) NOT NULL UNIQUE,
    email CHARACTER VARYING(50) NOT NULL UNIQUE,
    dob DATE NOT NULL,
    password CHARACTER VARYING(255) NOT NULL,
    role INTEGER NOT NULL,
    gender CHARACTER(1) NOT NULL,
    CONSTRAINT fk_member_role_id FOREIGN KEY (role) REFERENCES public.member_role(id)
);

CREATE TABLE public.product (
    id SERIAL PRIMARY KEY,
    name CHARACTER VARYING(255),
    description TEXT,
    unit_price NUMERIC NOT NULL,
    stock_quantity NUMERIC DEFAULT 0 NOT NULL,
    country CHARACTER VARYING(100),
    product_type CHARACTER VARYING(50),
    image_url CHARACTER VARYING(255) DEFAULT '/images/product.png',
    manufactured_on TIMESTAMP WITHOUT TIME ZONE
);

CREATE TABLE public.sale_order (
    id SERIAL PRIMARY KEY,
    member_id INTEGER,
    order_datetime TIMESTAMP WITHOUT TIME ZONE NOT NULL,
    status CHARACTER VARYING(10),
    CONSTRAINT fk_sale_order_member FOREIGN KEY (member_id) REFERENCES public.member(id)
);

CREATE TABLE public.sale_order_item (
    id SERIAL PRIMARY KEY,
    sale_order_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    quantity NUMERIC NOT NULL,
    CONSTRAINT fk_sale_order_item_sale_order FOREIGN KEY (sale_order_id) REFERENCES public.sale_order(id),
    CONSTRAINT fk_sale_order_item_product FOREIGN KEY (product_id) REFERENCES public.product(id)
);

-- ============================================
-- CREATE TABLES
-- ============================================

CREATE TABLE public.review (
    id SERIAL PRIMARY KEY,
    member_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    rating INTEGER NOT NULL,
    review_text TEXT NOT NULL,
    last_updated TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_review_member FOREIGN KEY (member_id) REFERENCES public.member(id),
    CONSTRAINT fk_review_product FOREIGN KEY (product_id) REFERENCES public.product(id),
    CONSTRAINT uq_review_member_product UNIQUE (member_id, product_id),
    CONSTRAINT chk_review_rating CHECK (rating BETWEEN 1 AND 5)
);

CREATE TABLE public.comment (
    id SERIAL PRIMARY KEY,
    review_id INTEGER NOT NULL,
    member_id INTEGER NOT NULL,
    parent_comment_id INTEGER,
    comment_text TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_comment_review FOREIGN KEY (review_id) REFERENCES public.review(id) ON DELETE CASCADE,
    CONSTRAINT fk_comment_member FOREIGN KEY (member_id) REFERENCES public.member(id),
    CONSTRAINT fk_comment_parent_comment FOREIGN KEY (parent_comment_id) REFERENCES public.comment(id) ON DELETE CASCADE
);

-- ############################################
-- PART 2: SAMPLE DATA
-- ############################################

-- ============================================
-- SEED: member_role
-- ============================================
INSERT INTO public.member_role (id, name) VALUES
(1, 'ADMIN'),
(2, 'USER');

SELECT setval(pg_get_serial_sequence('public.member_role', 'id'), 2, true);

-- ============================================
-- SEED: member
-- Passwords are bcrypt hashes of 'Password1!'
-- ============================================
INSERT INTO public.member (id, username, email, dob, password, role, gender) VALUES
(1,  'admin',        'admin@shop.com',        '1985-03-15', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 1, 'M'),
(2,  'johnsmith',    'john@example.com',      '1995-06-20', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'M'),
(3,  'janetaylor',   'jane@example.com',      '1998-11-05', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'F'),
(4,  'mikewong',     'mike@example.com',      '1990-02-28', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'M'),
(5,  'sarahlee',     'sarah@example.com',     '2000-07-14', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'F'),
(6,  'davidtan',     'david@example.com',     '1993-09-30', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'M'),
(7,  'emilychua',    'emily@example.com',     '1997-04-18', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'F'),
(8,  'ryanng',       'ryan@example.com',      '1988-12-01', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'M'),
(9,  'lisamei',      'lisa@example.com',      '2002-08-22', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'F'),
(10, 'tomkoh',       'tom@example.com',       '1991-01-10', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'M'),
(11, 'nancylim',     'nancy@example.com',     '1996-05-25', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'F'),
(12, 'kevinoh',      'kevin@example.com',     '1983-10-08', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'M'),
(13, 'gracetan',     'grace@example.com',     '1999-03-17', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'F'),
(14, 'bennylow',     'benny@example.com',     '1987-07-04', '$2b$10$aNPtYhCEsk3.tzvynpJSneg9h9wksT.6DEfPgqBm2C3KG7m1p.5Bi', 2, 'M');

SELECT setval(pg_get_serial_sequence('public.member', 'id'), 14, true);

-- ============================================
-- SEED: product (Stainless Steel Bottles)
-- ============================================
INSERT INTO public.product (id, name, description, unit_price, stock_quantity, country, product_type, image_url, manufactured_on) VALUES
(1,  'HydroMax Classic 500ml',         'A sleek 500ml single-wall stainless steel bottle, perfect for everyday hydration. Lightweight and durable with a leak-proof lid.',                                          18.90,  150, 'Singapore', 'Classic Bottle',     '/images/product.png', '2024-01-15 08:00:00'),
(2,  'HydroMax Insulated 750ml',       'Double-wall vacuum insulated 750ml bottle. Keeps drinks cold for 24 hours and hot for 12 hours. Features a wide-mouth opening for easy filling.',                         34.90,  120, 'Singapore', 'Insulated Bottle',   '/images/product.png', '2024-02-10 09:00:00'),
(3,  'HydroMax Pro 1 Litre',           'Heavy-duty 1-litre insulated bottle designed for outdoor adventures. BPA-free, sweat-proof exterior and includes a carabiner clip.',                                      42.90,   80, 'Singapore', 'Insulated Bottle',   '/images/product.png', '2024-03-05 10:00:00'),
(4,  'HydroMax Slim 350ml',            'Compact and slim 350ml bottle that fits in most cup holders and bags. Ideal for children and commuters. Available in brushed steel finish.',                               15.90,  200, 'Japan',     'Classic Bottle',     '/images/product.png', '2024-01-20 08:30:00'),
(5,  'HydroMax Sport 600ml',           'Ergonomic 600ml sports bottle with a flip-top straw lid. Insulated to keep drinks cold during intense workouts. Includes a non-slip grip sleeve.',                        38.90,   95, 'South Korea','Sports Bottle',     '/images/product.png', '2024-04-01 11:00:00'),
(6,  'HydroMax Tumbler 480ml',         'Wide-mouth 480ml tumbler with a sliding lid. Perfect for coffee, tea or cold beverages. Fits standard car cup holders.',                                                  29.90,  110, 'Singapore', 'Tumbler',            '/images/product.png', '2024-02-28 09:30:00'),
(7,  'HydroMax Kids 300ml',            'Fun and colourful 300ml bottle designed for kids. Lightweight, BPA-free and features a secure push-button lid to prevent spills.',                                        14.90,  180, 'Japan',     'Kids Bottle',        '/images/product.png', '2024-03-15 08:00:00'),
(8,  'HydroMax Infuser 600ml',         '600ml bottle with a built-in fruit infuser basket. Stainless steel body with a removable infuser rod. Great for flavoured water and detox drinks.',                       36.90,   70, 'South Korea','Infuser Bottle',    '/images/product.png', '2024-04-10 10:30:00'),
(9,  'HydroMax Flask 250ml',           'Compact 250ml hip flask-style bottle. Fits easily in a jacket pocket. Double-wall insulated to keep espresso or spirits at the right temperature.',                       22.90,   60, 'Germany',   'Flask',              '/images/product.png', '2024-01-30 07:00:00'),
(10, 'HydroMax Straw Bottle 700ml',    '700ml bottle with a built-in straw and carry handle. Insulated for all-day freshness. Ideal for hiking, cycling and outdoor activities.',                                 39.90,   85, 'Singapore', 'Sports Bottle',      '/images/product.png', '2024-05-01 09:00:00'),
(11, 'HydroMax Matte Black 500ml',     'Stylish matte black 500ml insulated bottle with a powder-coated finish. Keeps drinks cold for 24 hours. A popular choice for office and gym use.',                       32.90,  130, 'Singapore', 'Insulated Bottle',   '/images/product.png', '2024-03-20 08:00:00'),
(12, 'HydroMax Pastel Series 500ml',   'Limited edition 500ml bottle in pastel colour tones. Double-wall insulated with a soft-touch exterior. Comes in pink, mint and lavender.',                               33.90,  100, 'Japan',     'Insulated Bottle',   '/images/product.png', '2024-04-15 10:00:00'),
(13, 'HydroMax Collapsible 500ml',     'Innovative collapsible 500ml bottle made from food-grade stainless steel panels. Folds flat when empty for easy storage. Great for travel.',                             45.90,   50, 'Germany',   'Travel Bottle',      '/images/product.png', '2024-05-10 11:00:00'),
(14, 'HydroMax Filtered 800ml',        '800ml bottle with an integrated carbon filter that removes chlorine and impurities. Ideal for travel and outdoor use where water quality is uncertain.',                   55.90,   40, 'Germany',   'Filtered Bottle',    '/images/product.png', '2024-02-05 09:00:00'),
(15, 'HydroMax Corporate 500ml',       'Premium 500ml corporate gift bottle with laser-engraving-ready surface. Comes in a gift box. Minimum order of 10 units for custom engraving.',                           28.90,  250, 'Singapore', 'Corporate Gift',     '/images/product.png', '2024-01-10 08:00:00'),
(16, 'HydroMax Titanium 600ml',        'Ultra-lightweight 600ml bottle made from aerospace-grade titanium-coated stainless steel. Exceptionally durable and corrosion-resistant.',                               89.90,   30, 'Japan',     'Premium Bottle',     '/images/product.png', '2024-06-01 10:00:00'),
(17, 'HydroMax Brew Bottle 500ml',     '500ml bottle with a built-in tea strainer. Brew loose-leaf tea directly in the bottle. Double-wall insulated to maintain the perfect steeping temperature.',              37.90,   75, 'South Korea','Tea Bottle',        '/images/product.png', '2024-03-25 09:30:00'),
(18, 'HydroMax Protein Shaker 700ml',  '700ml shaker bottle with a stainless steel mixing ball. Leak-proof and odour-resistant. Ideal for protein shakes and pre-workout drinks.',                               31.90,   90, 'Singapore', 'Sports Bottle',      '/images/product.png', '2024-04-20 08:30:00'),
(19, 'HydroMax Narrow Mouth 1 Litre',  '1-litre narrow-mouth bottle for easy sipping without a straw. Insulated with a durable stainless steel exterior. Includes a loop cap for carrying.',                     44.90,   65, 'Germany',   'Insulated Bottle',   '/images/product.png', '2024-05-15 10:00:00'),
(20, 'HydroMax Bamboo Cap 500ml',      '500ml insulated bottle with a sustainable bamboo lid. Eco-friendly design combining stainless steel durability with natural bamboo aesthetics.',                          35.90,  115, 'Singapore', 'Eco Bottle',         '/images/product.png', '2024-06-10 09:00:00');

SELECT setval(pg_get_serial_sequence('public.product', 'id'), 20, true);

-- ============================================
-- SEED: sale_order
-- ============================================
INSERT INTO public.sale_order (id, member_id, order_datetime, status) VALUES
(1,  2,  '2025-01-05 10:30:00', 'COMPLETED'),
(2,  3,  '2025-01-08 14:15:00', 'COMPLETED'),
(3,  4,  '2025-01-12 09:00:00', 'COMPLETED'),
(4,  5,  '2025-01-15 16:45:00', 'COMPLETED'),
(5,  6,  '2025-01-20 11:00:00', 'COMPLETED'),
(6,  7,  '2025-01-22 13:30:00', 'COMPLETED'),
(7,  8,  '2025-02-01 10:00:00', 'COMPLETED'),
(8,  9,  '2025-02-05 15:00:00', 'COMPLETED'),
(9,  10, '2025-02-10 09:30:00', 'COMPLETED'),
(10, 11, '2025-02-14 12:00:00', 'COMPLETED'),
(11, 12, '2025-02-18 14:00:00', 'COMPLETED'),
(12, 13, '2025-02-22 10:30:00', 'COMPLETED'),
(13, 14, '2025-02-25 16:00:00', 'COMPLETED'),
(14, 2,  '2025-03-01 11:00:00', 'COMPLETED'),
(15, 3,  '2025-03-05 13:00:00', 'COMPLETED'),
(16, 4,  '2025-03-10 09:00:00', 'PACKING'),
(17, 5,  '2025-03-12 14:30:00', 'PACKING'),
(18, 6,  '2025-03-15 10:00:00', 'CANCELLED'),
(19, 7,  '2025-03-18 15:00:00', 'COMPLETED'),
(20, 8,  '2025-03-20 11:30:00', 'COMPLETED'),
(21, 2,  '2025-04-01 10:00:00', 'COMPLETED'),
(22, 9,  '2025-04-05 14:00:00', 'COMPLETED'),
(23, 10, '2025-04-08 09:30:00', 'PACKING'),
(24, 11, '2025-04-10 12:00:00', 'COMPLETED'),
(25, 12, '2025-04-15 16:00:00', 'COMPLETED'),
(26, 13, '2025-04-18 10:30:00', 'CANCELLED'),
(27, 14, '2025-04-20 13:00:00', 'COMPLETED'),
(28, 3,  '2025-04-22 11:00:00', 'COMPLETED'),
(29, 5,  '2025-04-25 14:30:00', 'COMPLETED'),
(30, 6,  '2025-04-28 09:00:00', 'COMPLETED'),
(31, 2,  '2025-05-02 10:00:00', 'PACKING');

SELECT setval(pg_get_serial_sequence('public.sale_order', 'id'), 31, true);

-- ============================================
-- SEED: sale_order_item
-- ============================================
INSERT INTO public.sale_order_item (id, sale_order_id, product_id, quantity) VALUES
(1,  1,  1,  2),
(2,  1,  5,  1),
(3,  2,  2,  1),
(4,  2,  7,  3),
(5,  3,  3,  1),
(6,  3,  11, 2),
(7,  4,  4,  4),
(8,  4,  6,  1),
(9,  5,  8,  1),
(10, 5,  12, 2),
(11, 6,  9,  1),
(12, 6,  13, 1),
(13, 7,  10, 2),
(14, 7,  14, 1),
(15, 8,  15, 5),
(16, 8,  1,  1),
(17, 9,  16, 1),
(18, 9,  2,  2),
(19, 10, 17, 1),
(20, 10, 5,  2),
(21, 11, 18, 2),
(22, 11, 6,  1),
(23, 12, 19, 1),
(24, 12, 3,  1),
(25, 13, 20, 2),
(26, 13, 7,  2),
(27, 14, 1,  3),
(28, 14, 11, 1),
(29, 15, 2,  2),
(30, 15, 8,  1),
(31, 16, 4,  2),
(32, 17, 5,  1),
(33, 18, 9,  1),
(34, 19, 10, 3),
(35, 19, 15, 2),
(36, 20, 12, 1),
(37, 20, 16, 1),
(38, 21, 3,  1),
(39, 21, 17, 2),
(40, 22, 6,  2),
(41, 22, 18, 1),
(42, 23, 13, 1),
(43, 24, 14, 1),
(44, 24, 20, 3),
(45, 25, 1,  2),
(46, 25, 4,  1),
(47, 26, 7,  1),
(48, 27, 19, 1),
(49, 27, 2,  1),
(50, 28, 11, 2),
(51, 28, 5,  1);

SELECT setval(pg_get_serial_sequence('public.sale_order_item', 'id'), 51, true);

-- ############################################
-- PART 3: FUNCTIONS AND STORED PROCEDURES
-- ############################################

-- Stored procedures and functions for reviews, comments and the admin dashboard.
-- Validation is done here so the rules also apply when called directly from pgAdmin.

DROP PROCEDURE IF EXISTS create_review(INT, INT, INT, INT, TEXT);

-- ==========================================
-- REVIEWS
-- ==========================================

-- 1. Create a review for a product the member has ordered, once the order is COMPLETED
CREATE OR REPLACE PROCEDURE create_review(
    IN p_member_id INT,
    IN p_product_id INT,
    IN p_rating INT,
    IN p_review_text TEXT
)
AS $$
BEGIN
    -- Rating and text must be valid
    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    IF p_review_text IS NULL OR TRIM(p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM product WHERE id = p_product_id) THEN
        RAISE EXCEPTION 'Product not found.';
    END IF;

    -- The member must have ordered the product
    IF NOT EXISTS (
        SELECT 1
        FROM sale_order so
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        WHERE so.member_id = p_member_id
          AND soi.product_id = p_product_id
    ) THEN
        RAISE EXCEPTION 'You can only review products you have ordered.';
    END IF;

    -- At least one of those orders must be COMPLETED
    IF NOT EXISTS (
        SELECT 1
        FROM sale_order so
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        WHERE so.member_id = p_member_id
          AND soi.product_id = p_product_id
          AND so.status = 'COMPLETED'
    ) THEN
        RAISE EXCEPTION 'You can only review a product after your order is COMPLETED.';
    END IF;

    -- One review per member per product
    IF EXISTS (
        SELECT 1 FROM review
        WHERE member_id = p_member_id AND product_id = p_product_id
    ) THEN
        RAISE EXCEPTION 'You have already reviewed this product.';
    END IF;

    INSERT INTO review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, TRIM(p_review_text));
END;
$$ LANGUAGE plpgsql;


-- 2. Update the member's own review
CREATE OR REPLACE PROCEDURE update_review(
    IN p_review_id INT,
    IN p_member_id INT,
    IN p_rating INT,
    IN p_review_text TEXT
)
AS $$
DECLARE
    v_owner INT;
BEGIN
    -- The review must exist and belong to the member
    SELECT member_id INTO v_owner FROM review WHERE id = p_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    IF p_member_id IS NULL OR v_owner <> p_member_id THEN
        RAISE EXCEPTION 'You can only update your own reviews.';
    END IF;

    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    IF p_review_text IS NULL OR TRIM(p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    UPDATE review
    SET rating = p_rating,
        review_text = TRIM(p_review_text),
        last_updated = CURRENT_TIMESTAMP
    WHERE id = p_review_id;
END;
$$ LANGUAGE plpgsql;


-- 3. Delete the member's own review (its comments are removed by ON DELETE CASCADE)
CREATE OR REPLACE PROCEDURE delete_review(
    IN p_review_id INT,
    IN p_member_id INT
)
AS $$
DECLARE
    v_owner INT;
BEGIN
    SELECT member_id INTO v_owner FROM review WHERE id = p_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    IF p_member_id IS NULL OR v_owner <> p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own reviews.';
    END IF;

    DELETE FROM review WHERE id = p_review_id;
END;
$$ LANGUAGE plpgsql;


-- 4. Retrieve all reviews of a member, newest first
CREATE OR REPLACE FUNCTION get_reviews(p_member_id INT)
RETURNS TABLE (
    review_id INT,
    product_id INT,
    product_name VARCHAR(255),
    rating INT,
    review_text TEXT,
    last_updated TIMESTAMPTZ
)
AS $$
BEGIN
    RETURN QUERY
    SELECT r.id, r.product_id, p.name, r.rating, r.review_text, r.last_updated
    FROM review r
    JOIN product p ON p.id = r.product_id
    WHERE r.member_id = p_member_id
    ORDER BY r.id DESC;
END;
$$ LANGUAGE plpgsql;


-- ==========================================
-- COMMENTS
-- ==========================================

-- 5. Create a comment on a review. A NULL parent makes it a top-level comment,
--    otherwise it is a reply to that comment.
CREATE OR REPLACE PROCEDURE create_comment(
    IN p_member_id INT,
    IN p_review_id INT,
    IN p_parent_comment_id INT,
    IN p_comment_text TEXT
)
AS $$
DECLARE
    v_review_author INT;
    v_parent_review INT;
    v_parent_author INT;
BEGIN
    IF p_comment_text IS NULL OR TRIM(p_comment_text) = '' THEN
        RAISE EXCEPTION 'Comment text cannot be empty.';
    END IF;

    IF p_member_id IS NULL OR NOT EXISTS (SELECT 1 FROM member WHERE id = p_member_id) THEN
        RAISE EXCEPTION 'Member not found.';
    END IF;

    SELECT member_id INTO v_review_author FROM review WHERE id = p_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    IF p_parent_comment_id IS NULL THEN
        -- Top-level comment: the review author cannot comment on their own review
        IF p_member_id = v_review_author THEN
            RAISE EXCEPTION 'You cannot add a top-level comment on your own review. You can reply to other members'' comments.';
        END IF;
    ELSE
        -- Reply: the parent comment must exist and belong to the same review
        SELECT review_id, member_id INTO v_parent_review, v_parent_author
        FROM comment WHERE id = p_parent_comment_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'The comment you are replying to was not found.';
        END IF;

        IF v_parent_review <> p_review_id THEN
            RAISE EXCEPTION 'The comment you are replying to belongs to a different review.';
        END IF;

        -- The review author may only reply to comments made by other members
        IF p_member_id = v_review_author AND v_parent_author = p_member_id THEN
            RAISE EXCEPTION 'The review author can only reply to comments made by other members.';
        END IF;
    END IF;

    INSERT INTO comment (review_id, member_id, parent_comment_id, comment_text)
    VALUES (p_review_id, p_member_id, p_parent_comment_id, TRIM(p_comment_text));
END;
$$ LANGUAGE plpgsql;


-- 6. Retrieve all comments of a review (top-level comments and replies).
--    Ordered by id, so a parent always comes before its replies and the page can build the thread in one pass.
CREATE OR REPLACE FUNCTION get_comments(p_review_id INT)
RETURNS TABLE (
    comment_id INT,
    review_id INT,
    parent_comment_id INT,
    member_id INT,
    username VARCHAR(50),
    comment_text TEXT,
    created_at TIMESTAMPTZ
)
AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM review WHERE id = p_review_id) THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    RETURN QUERY
    SELECT c.id, c.review_id, c.parent_comment_id, c.member_id, m.username, c.comment_text, c.created_at
    FROM comment c
    JOIN member m ON m.id = c.member_id
    WHERE c.review_id = p_review_id
    ORDER BY c.id;
END;
$$ LANGUAGE plpgsql;


-- 7. Delete the member's own comment (its replies are removed by ON DELETE CASCADE)
CREATE OR REPLACE PROCEDURE delete_comment(
    IN p_comment_id INT,
    IN p_member_id INT
)
AS $$
DECLARE
    v_owner INT;
BEGIN
    SELECT member_id INTO v_owner FROM comment WHERE id = p_comment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Comment not found.';
    END IF;

    IF p_member_id IS NULL OR v_owner <> p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own comments.';
    END IF;

    DELETE FROM comment WHERE id = p_comment_id;
END;
$$ LANGUAGE plpgsql;


-- ==========================================
-- ADMIN DASHBOARD
-- ==========================================

-- 8. Sale order summary. Every filter is optional (NULL = no filter) and they can be combined.
--    p_group_by 'none' returns one row per ordered product. The other options group the
--    filtered rows and return order count, customer count, quantity, revenue and average
--    order value: all, product, category, member, gender, age_group, status.
--    p_sort_by: order_date, total_amount, quantity, order_count, customer_name, status.
--    In grouped results, customer_name and status sort by the group name.
CREATE OR REPLACE FUNCTION get_sale_order_summary(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL,
    p_product_type VARCHAR DEFAULT NULL,
    p_gender VARCHAR DEFAULT NULL,
    p_status VARCHAR DEFAULT NULL,
    p_age_group VARCHAR DEFAULT NULL,
    p_group_by VARCHAR DEFAULT 'none',
    p_sort_by VARCHAR DEFAULT 'order_date'
)
RETURNS TABLE (
    order_id INT,
    order_date TIMESTAMP,
    customer_name VARCHAR(50),
    gender CHAR(1),
    product_name VARCHAR(255),
    category VARCHAR(50),
    quantity NUMERIC,
    unit_price NUMERIC,
    total_amount NUMERIC,
    status VARCHAR(10),
    group_label VARCHAR(255),
    order_count BIGINT,
    customer_count BIGINT,
    avg_order_value NUMERIC
)
AS $$
DECLARE
    v_min_age INT := 0;
    v_max_age INT := 200;
BEGIN
    -- Validate the options
    IF p_group_by IS NULL OR p_group_by NOT IN
        ('none', 'all', 'product', 'category', 'member', 'gender', 'age_group', 'status') THEN
        RAISE EXCEPTION 'Invalid group by. Use none, all, product, category, member, gender, age_group or status.';
    END IF;

    IF p_sort_by IS NULL OR p_sort_by NOT IN
        ('order_date', 'total_amount', 'quantity', 'order_count', 'customer_name', 'status') THEN
        RAISE EXCEPTION 'Invalid sort by. Use order_date, total_amount, quantity, order_count, customer_name or status.';
    END IF;

    IF p_start_date IS NOT NULL AND p_end_date IS NOT NULL AND p_start_date > p_end_date THEN
        RAISE EXCEPTION 'Start date cannot be after end date.';
    END IF;

    IF p_gender IS NOT NULL AND p_gender NOT IN ('M', 'F') THEN
        RAISE EXCEPTION 'Gender must be M or F.';
    END IF;

    IF p_status IS NOT NULL AND p_status NOT IN ('COMPLETED', 'PACKING', 'CANCELLED') THEN
        RAISE EXCEPTION 'Status must be COMPLETED, PACKING or CANCELLED.';
    END IF;

    IF p_age_group IS NOT NULL AND p_age_group NOT IN ('Under 25', '25-34', '35-44', '45 and above') THEN
        RAISE EXCEPTION 'Age group must be Under 25, 25-34, 35-44 or 45 and above.';
    END IF;

    -- Turn the age group filter into an age range
    IF p_age_group = 'Under 25' THEN
        v_max_age := 24;
    ELSIF p_age_group = '25-34' THEN
        v_min_age := 25;
        v_max_age := 34;
    ELSIF p_age_group = '35-44' THEN
        v_min_age := 35;
        v_max_age := 44;
    ELSIF p_age_group = '45 and above' THEN
        v_min_age := 45;
    END IF;

    IF p_group_by = 'none' THEN
        -- One row per ordered product, no grouping
        RETURN QUERY
        SELECT t.order_id, t.order_datetime, t.username, t.gender, t.product_name, t.product_type,
               t.quantity, t.unit_price, t.line_total, t.status,
               CAST(NULL AS VARCHAR(255)), CAST(NULL AS BIGINT), CAST(NULL AS BIGINT), CAST(NULL AS NUMERIC)
        FROM (
            -- Join the four tables and work out each line total and the member's age
            SELECT so.id AS order_id, soi.id AS item_id, so.order_datetime, so.status,
                   m.id AS member_id, m.username, m.gender,
                   p.name AS product_name, p.product_type, soi.quantity, p.unit_price,
                   soi.quantity * p.unit_price AS line_total,
                   DATE_PART('year', CURRENT_DATE) - DATE_PART('year', m.dob) AS age
            FROM sale_order so
            JOIN member m ON m.id = so.member_id
            JOIN sale_order_item soi ON soi.sale_order_id = so.id
            JOIN product p ON p.id = soi.product_id
        ) t
        WHERE (p_start_date IS NULL OR t.order_datetime >= p_start_date)
          AND (p_end_date IS NULL OR t.order_datetime < p_end_date + 1)
          AND (p_product_type IS NULL OR t.product_type = p_product_type)
          AND (p_gender IS NULL OR t.gender = p_gender)
          AND (p_status IS NULL OR t.status = p_status)
          AND t.age BETWEEN v_min_age AND v_max_age
        ORDER BY
            CASE WHEN p_sort_by = 'total_amount' THEN t.line_total END DESC,
            CASE WHEN p_sort_by = 'quantity' THEN t.quantity END DESC,
            CASE WHEN p_sort_by = 'customer_name' THEN t.username END ASC,
            CASE WHEN p_sort_by = 'status' THEN t.status END ASC,
            t.order_datetime DESC, t.order_id DESC, t.item_id;
    ELSE
        -- Grouped summary: g.group_label holds the value each row is grouped by
        RETURN QUERY
        SELECT CAST(NULL AS INT), MAX(g.order_datetime), CAST(NULL AS VARCHAR(50)), CAST(NULL AS CHAR(1)),
               CAST(NULL AS VARCHAR(255)), CAST(NULL AS VARCHAR(50)),
               SUM(g.quantity), CAST(NULL AS NUMERIC), SUM(g.line_total), CAST(NULL AS VARCHAR(10)),
               g.group_label,
               COUNT(DISTINCT g.order_id), COUNT(DISTINCT g.member_id),
               ROUND(SUM(g.line_total) / COUNT(DISTINCT g.order_id), 2)
        FROM (
            SELECT t.*,
                   CASE p_group_by
                       WHEN 'all' THEN 'All orders'
                       WHEN 'product' THEN t.product_name
                       WHEN 'category' THEN t.product_type
                       WHEN 'member' THEN t.username
                       WHEN 'gender' THEN CASE t.gender WHEN 'M' THEN 'Male' ELSE 'Female' END
                       WHEN 'age_group' THEN
                           CASE WHEN t.age < 25 THEN 'Under 25'
                                WHEN t.age < 35 THEN '25-34'
                                WHEN t.age < 45 THEN '35-44'
                                ELSE '45 and above' END
                       WHEN 'status' THEN t.status
                   END AS group_label
            FROM (
                SELECT so.id AS order_id, soi.id AS item_id, so.order_datetime, so.status,
                       m.id AS member_id, m.username, m.gender,
                       p.name AS product_name, p.product_type, soi.quantity, p.unit_price,
                       soi.quantity * p.unit_price AS line_total,
                       DATE_PART('year', CURRENT_DATE) - DATE_PART('year', m.dob) AS age
                FROM sale_order so
                JOIN member m ON m.id = so.member_id
                JOIN sale_order_item soi ON soi.sale_order_id = so.id
                JOIN product p ON p.id = soi.product_id
            ) t
            WHERE (p_start_date IS NULL OR t.order_datetime >= p_start_date)
              AND (p_end_date IS NULL OR t.order_datetime < p_end_date + 1)
              AND (p_product_type IS NULL OR t.product_type = p_product_type)
              AND (p_gender IS NULL OR t.gender = p_gender)
              AND (p_status IS NULL OR t.status = p_status)
              AND t.age BETWEEN v_min_age AND v_max_age
        ) g
        GROUP BY g.group_label
        ORDER BY
            CASE WHEN p_sort_by = 'total_amount' THEN SUM(g.line_total) END DESC,
            CASE WHEN p_sort_by = 'quantity' THEN SUM(g.quantity) END DESC,
            CASE WHEN p_sort_by = 'order_count' THEN COUNT(DISTINCT g.order_id) END DESC,
            CASE WHEN p_sort_by IN ('customer_name', 'status') THEN g.group_label END ASC,
            MAX(g.order_datetime) DESC, g.group_label;
    END IF;
END;
$$ LANGUAGE plpgsql;

