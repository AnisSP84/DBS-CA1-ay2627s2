-- Stored procedures and functions for reviews and comments.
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
