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
