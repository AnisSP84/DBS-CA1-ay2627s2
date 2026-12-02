-- ==========================================
-- REVIEW STORED PROCEDURES & FUNCTIONS
-- ==========================================

-- 1. Create a new review (validates COMPLETED order & product ownership)
CREATE OR REPLACE PROCEDURE create_review(
    IN p_member_id INT,
    IN p_product_id INT,
    IN p_sale_order_id INT,
    IN p_rating INT,
    IN p_review_text TEXT
)
AS $$
BEGIN
    -- Validate rating range
    IF p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    -- Validate review text is not empty
    IF p_review_text IS NULL OR TRIM(p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    -- Validate that the member ordered this product in a COMPLETED order
    IF NOT EXISTS (
        SELECT 1
        FROM sale_order so
        JOIN sale_order_item soi ON so.id = soi.sale_order_id
        WHERE so.id = p_sale_order_id
          AND so.member_id = p_member_id
          AND soi.product_id = p_product_id
          AND so.status = 'COMPLETED'
    ) THEN
        RAISE EXCEPTION 'You can only review products from your own COMPLETED orders.';
    END IF;

    -- Prevent duplicate review for the same product in the same order
    IF EXISTS (
        SELECT 1 FROM review
        WHERE member_id = p_member_id
          AND product_id = p_product_id
          AND sale_order_id = p_sale_order_id
    ) THEN
        RAISE EXCEPTION 'You have already reviewed this product for this order.';
    END IF;

    INSERT INTO review (member_id, product_id, sale_order_id, rating, review_text, last_updated)
    VALUES (p_member_id, p_product_id, p_sale_order_id, p_rating, p_review_text, CURRENT_TIMESTAMP);
END;
$$ LANGUAGE plpgsql;


-- 2. Update an existing review (validates ownership)
CREATE OR REPLACE PROCEDURE update_review(
    IN p_review_id INT,
    IN p_member_id INT,
    IN p_rating INT,
    IN p_review_text TEXT
)
AS $$
BEGIN
    IF p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    IF p_review_text IS NULL OR TRIM(p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM review WHERE id = p_review_id AND member_id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Review not found or you do not have permission to update this review.';
    END IF;

    UPDATE review
    SET rating = p_rating,
        review_text = p_review_text,
        last_updated = CURRENT_TIMESTAMP
    WHERE id = p_review_id AND member_id = p_member_id;
END;
$$ LANGUAGE plpgsql;


-- 3. Delete an existing review (validates ownership; cascades to comments)
CREATE OR REPLACE PROCEDURE delete_review(
    IN p_review_id INT,
    IN p_member_id INT
)
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM review WHERE id = p_review_id AND member_id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Review not found or you do not have permission to delete this review.';
    END IF;

    DELETE FROM review
    WHERE id = p_review_id AND member_id = p_member_id;
END;
$$ LANGUAGE plpgsql;


-- 4. Retrieve all reviews of a member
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
    SELECT 
        r.id AS review_id,
        r.product_id,
        p.name AS product_name,
        r.rating,
        r.review_text,
        r.last_updated
    FROM review r
    JOIN product p ON r.product_id = p.id
    WHERE r.member_id = p_member_id
    ORDER BY r.last_updated DESC;
END;
$$ LANGUAGE plpgsql;