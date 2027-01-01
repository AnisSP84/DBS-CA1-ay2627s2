--
-- PostgreSQL database dump
--

\restrict Bus5zqqfvCKGf29TTzDCftIeyDKNBs99eUD1ECwhZifKbpFQNVuVFqHSaoLh8ld

-- Dumped from database version 18.3
-- Dumped by pg_dump version 18.3

-- Started on 2026-12-31 23:01:24

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 250 (class 1255 OID 25708)
-- Name: create_comment(integer, integer, integer, text); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.create_comment(IN p_member_id integer, IN p_review_id integer, IN p_parent_comment_id integer, IN p_comment_text text)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 246 (class 1255 OID 25704)
-- Name: create_review(integer, integer, integer, text); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.create_review(IN p_member_id integer, IN p_product_id integer, IN p_rating integer, IN p_review_text text)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 233 (class 1255 OID 25710)
-- Name: delete_comment(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.delete_comment(IN p_comment_id integer, IN p_member_id integer)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 248 (class 1255 OID 25706)
-- Name: delete_review(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.delete_review(IN p_review_id integer, IN p_member_id integer)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 251 (class 1255 OID 25709)
-- Name: get_comments(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_comments(p_review_id integer) RETURNS TABLE(comment_id integer, review_id integer, parent_comment_id integer, member_id integer, username character varying, comment_text text, created_at timestamp with time zone)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 249 (class 1255 OID 25707)
-- Name: get_reviews(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_reviews(p_member_id integer) RETURNS TABLE(review_id integer, product_id integer, product_name character varying, rating integer, review_text text, last_updated timestamp with time zone)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT r.id, r.product_id, p.name, r.rating, r.review_text, r.last_updated
    FROM review r
    JOIN product p ON p.id = r.product_id
    WHERE r.member_id = p_member_id
    ORDER BY r.id DESC;
END;
$$;


--
-- TOC entry 234 (class 1255 OID 25711)
-- Name: get_sale_order_summary(date, date, character varying, character varying, character varying, character varying, character varying, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_sale_order_summary(p_start_date date DEFAULT NULL::date, p_end_date date DEFAULT NULL::date, p_product_type character varying DEFAULT NULL::character varying, p_gender character varying DEFAULT NULL::character varying, p_status character varying DEFAULT NULL::character varying, p_age_group character varying DEFAULT NULL::character varying, p_group_by character varying DEFAULT 'none'::character varying, p_sort_by character varying DEFAULT 'order_date'::character varying) RETURNS TABLE(order_id integer, order_date timestamp without time zone, customer_name character varying, gender character, product_name character varying, category character varying, quantity numeric, unit_price numeric, total_amount numeric, status character varying, group_label character varying, order_count bigint, customer_count bigint, avg_order_value numeric)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 247 (class 1255 OID 25705)
-- Name: update_review(integer, integer, integer, text); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.update_review(IN p_review_id integer, IN p_member_id integer, IN p_rating integer, IN p_review_text text)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 232 (class 1259 OID 25675)
-- Name: comment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.comment (
    id integer NOT NULL,
    review_id integer NOT NULL,
    member_id integer NOT NULL,
    parent_comment_id integer,
    comment_text text NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- TOC entry 231 (class 1259 OID 25674)
-- Name: comment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.comment_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5087 (class 0 OID 0)
-- Dependencies: 231
-- Name: comment_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.comment_id_seq OWNED BY public.comment.id;


--
-- TOC entry 222 (class 1259 OID 25572)
-- Name: member; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member (
    id integer NOT NULL,
    username character varying(50) NOT NULL,
    email character varying(50) NOT NULL,
    dob date NOT NULL,
    password character varying(255) NOT NULL,
    role integer NOT NULL,
    gender character(1) NOT NULL
);


--
-- TOC entry 221 (class 1259 OID 25571)
-- Name: member_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5088 (class 0 OID 0)
-- Dependencies: 221
-- Name: member_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_id_seq OWNED BY public.member.id;


--
-- TOC entry 220 (class 1259 OID 25564)
-- Name: member_role; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member_role (
    id integer NOT NULL,
    name character varying(25)
);


--
-- TOC entry 219 (class 1259 OID 25563)
-- Name: member_role_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_role_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5089 (class 0 OID 0)
-- Dependencies: 219
-- Name: member_role_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_role_id_seq OWNED BY public.member_role.id;


--
-- TOC entry 224 (class 1259 OID 25595)
-- Name: product; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.product (
    id integer NOT NULL,
    name character varying(255),
    description text,
    unit_price numeric NOT NULL,
    stock_quantity numeric DEFAULT 0 NOT NULL,
    country character varying(100),
    product_type character varying(50),
    image_url character varying(255) DEFAULT '/images/product.png'::character varying,
    manufactured_on timestamp without time zone
);


--
-- TOC entry 223 (class 1259 OID 25594)
-- Name: product_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.product_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5090 (class 0 OID 0)
-- Dependencies: 223
-- Name: product_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.product_id_seq OWNED BY public.product.id;


--
-- TOC entry 230 (class 1259 OID 25646)
-- Name: review; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.review (
    id integer NOT NULL,
    member_id integer NOT NULL,
    product_id integer NOT NULL,
    rating integer NOT NULL,
    review_text text NOT NULL,
    last_updated timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT chk_review_rating CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- TOC entry 229 (class 1259 OID 25645)
-- Name: review_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.review_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5091 (class 0 OID 0)
-- Dependencies: 229
-- Name: review_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.review_id_seq OWNED BY public.review.id;


--
-- TOC entry 226 (class 1259 OID 25609)
-- Name: sale_order; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order (
    id integer NOT NULL,
    member_id integer,
    order_datetime timestamp without time zone NOT NULL,
    status character varying(10)
);


--
-- TOC entry 225 (class 1259 OID 25608)
-- Name: sale_order_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5092 (class 0 OID 0)
-- Dependencies: 225
-- Name: sale_order_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_id_seq OWNED BY public.sale_order.id;


--
-- TOC entry 228 (class 1259 OID 25623)
-- Name: sale_order_item; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order_item (
    id integer NOT NULL,
    sale_order_id integer NOT NULL,
    product_id integer NOT NULL,
    quantity numeric NOT NULL
);


--
-- TOC entry 227 (class 1259 OID 25622)
-- Name: sale_order_item_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5093 (class 0 OID 0)
-- Dependencies: 227
-- Name: sale_order_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_item_id_seq OWNED BY public.sale_order_item.id;


--
-- TOC entry 4903 (class 2604 OID 25678)
-- Name: comment id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment ALTER COLUMN id SET DEFAULT nextval('public.comment_id_seq'::regclass);


--
-- TOC entry 4895 (class 2604 OID 25575)
-- Name: member id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member ALTER COLUMN id SET DEFAULT nextval('public.member_id_seq'::regclass);


--
-- TOC entry 4894 (class 2604 OID 25567)
-- Name: member_role id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role ALTER COLUMN id SET DEFAULT nextval('public.member_role_id_seq'::regclass);


--
-- TOC entry 4896 (class 2604 OID 25598)
-- Name: product id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product ALTER COLUMN id SET DEFAULT nextval('public.product_id_seq'::regclass);


--
-- TOC entry 4901 (class 2604 OID 25649)
-- Name: review id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review ALTER COLUMN id SET DEFAULT nextval('public.review_id_seq'::regclass);


--
-- TOC entry 4899 (class 2604 OID 25612)
-- Name: sale_order id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order ALTER COLUMN id SET DEFAULT nextval('public.sale_order_id_seq'::regclass);


--
-- TOC entry 4900 (class 2604 OID 25626)
-- Name: sale_order_item id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item ALTER COLUMN id SET DEFAULT nextval('public.sale_order_item_id_seq'::regclass);


--
-- TOC entry 4925 (class 2606 OID 25688)
-- Name: comment comment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT comment_pkey PRIMARY KEY (id);


--
-- TOC entry 4909 (class 2606 OID 25588)
-- Name: member member_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_email_key UNIQUE (email);


--
-- TOC entry 4911 (class 2606 OID 25584)
-- Name: member member_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_pkey PRIMARY KEY (id);


--
-- TOC entry 4907 (class 2606 OID 25570)
-- Name: member_role member_role_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role
    ADD CONSTRAINT member_role_pkey PRIMARY KEY (id);


--
-- TOC entry 4913 (class 2606 OID 25586)
-- Name: member member_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_username_key UNIQUE (username);


--
-- TOC entry 4915 (class 2606 OID 25607)
-- Name: product product_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product
    ADD CONSTRAINT product_pkey PRIMARY KEY (id);


--
-- TOC entry 4921 (class 2606 OID 25661)
-- Name: review review_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_pkey PRIMARY KEY (id);


--
-- TOC entry 4919 (class 2606 OID 25634)
-- Name: sale_order_item sale_order_item_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT sale_order_item_pkey PRIMARY KEY (id);


--
-- TOC entry 4917 (class 2606 OID 25616)
-- Name: sale_order sale_order_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT sale_order_pkey PRIMARY KEY (id);


--
-- TOC entry 4923 (class 2606 OID 25663)
-- Name: review uq_review_member_product; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT uq_review_member_product UNIQUE (member_id, product_id);


--
-- TOC entry 4932 (class 2606 OID 25694)
-- Name: comment fk_comment_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_member FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4933 (class 2606 OID 25699)
-- Name: comment fk_comment_parent_comment; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_parent_comment FOREIGN KEY (parent_comment_id) REFERENCES public.comment(id) ON DELETE CASCADE;


--
-- TOC entry 4934 (class 2606 OID 25689)
-- Name: comment fk_comment_review; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_review FOREIGN KEY (review_id) REFERENCES public.review(id) ON DELETE CASCADE;


--
-- TOC entry 4926 (class 2606 OID 25589)
-- Name: member fk_member_role_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT fk_member_role_id FOREIGN KEY (role) REFERENCES public.member_role(id);


--
-- TOC entry 4930 (class 2606 OID 25664)
-- Name: review fk_review_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT fk_review_member FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4931 (class 2606 OID 25669)
-- Name: review fk_review_product; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT fk_review_product FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4928 (class 2606 OID 25640)
-- Name: sale_order_item fk_sale_order_item_product; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_product FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4929 (class 2606 OID 25635)
-- Name: sale_order_item fk_sale_order_item_sale_order; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_sale_order FOREIGN KEY (sale_order_id) REFERENCES public.sale_order(id);


--
-- TOC entry 4927 (class 2606 OID 25617)
-- Name: sale_order fk_sale_order_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT fk_sale_order_member FOREIGN KEY (member_id) REFERENCES public.member(id);


-- Completed on 2026-12-31 23:01:25

--
-- PostgreSQL database dump complete
--

\unrestrict Bus5zqqfvCKGf29TTzDCftIeyDKNBs99eUD1ECwhZifKbpFQNVuVFqHSaoLh8ld

