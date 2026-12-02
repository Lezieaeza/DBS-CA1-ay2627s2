-- ==============================================================================
-- 1. get_reviews (Function)
-- ==============================================================================
CREATE OR REPLACE FUNCTION get_reviews(p_member_id INT)
RETURNS TABLE (
    review_id INT,
    product_id INT,
    rating INT,
    review_text TEXT,
    updated_at TIMESTAMP
) 
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY 
    SELECT r.id, r.product_id, r.rating, r.review_text, r.updated_at
    FROM public.review r
    WHERE r.member_id = p_member_id;
END;
$$;

-- ==============================================================================
-- 2. create_review (Procedure)
-- ==============================================================================
CREATE OR REPLACE PROCEDURE create_review(
    p_member_id INT, 
    p_product_id INT, 
    p_rating INT, 
    p_review_text TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_ordered_count INT;
BEGIN
    -- Validation: Check if member ordered the product and order is COMPLETED
    SELECT COUNT(*) INTO v_ordered_count
    FROM public.sale_order_item soi
    JOIN public.sale_order so ON soi.sale_order_id = so.id
    WHERE so.member_id = p_member_id 
      AND soi.product_id = p_product_id 
      AND so.status = 'COMPLETED';

    IF v_ordered_count = 0 THEN
        RAISE EXCEPTION 'You can only review products you have ordered and that have a COMPLETED status.';
    END IF;

    -- Insert Review
    INSERT INTO public.review (member_id, product_id, rating, review_text, updated_at, creation_date)
    VALUES (p_member_id, p_product_id, p_rating, p_review_text, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);
END;
$$;

-- ==============================================================================
-- 3. update_review (Procedure)
-- ==============================================================================
CREATE OR REPLACE PROCEDURE update_review(
    p_review_id INT, 
    p_member_id INT, 
    p_rating INT, 
    p_review_text TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_author_id INT;
BEGIN
    -- Validation: Check if member is the author
    SELECT member_id INTO v_author_id FROM public.review WHERE id = p_review_id;
    
    IF v_author_id IS NULL THEN
        RAISE EXCEPTION 'Review not found.';
    END IF;

    IF v_author_id != p_member_id THEN
        RAISE EXCEPTION 'You can only update your own reviews.';
    END IF;

    -- Update Review
    UPDATE public.review
    SET rating = p_rating, review_text = p_review_text, updated_at = CURRENT_TIMESTAMP
    WHERE id = p_review_id;
END;
$$;

-- ==============================================================================
-- 4. delete_review (Procedure)
-- ==============================================================================
CREATE OR REPLACE PROCEDURE delete_review(
    p_review_id INT, 
    p_member_id INT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_author_id INT;
BEGIN
    -- Validation: Check if member is the author
    SELECT member_id INTO v_author_id FROM public.review WHERE id = p_review_id;
    
    IF v_author_id != p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own reviews.';
    END IF;

    -- Delete Review (Comments will auto-delete due to ON DELETE CASCADE)
    DELETE FROM public.review WHERE id = p_review_id;
END;
$$;

-- ==============================================================================
-- 5. get_comments (Function)
-- ==============================================================================
CREATE OR REPLACE FUNCTION get_comments(p_review_id INT)
RETURNS TABLE (
    comment_id INT,
    member_id INT,
    comment_text TEXT,
    parent_comment_id INT,
    created_at TIMESTAMP
) 
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY 
    SELECT c.id, c.member_id, c.comment_text, c.parent_comment_id, c.created_at
    FROM public.comment c
    WHERE c.review_id = p_review_id
    ORDER BY c.created_at ASC;
END;
$$;

-- ==============================================================================
-- 6. create_comment (Procedure)
-- ==============================================================================
CREATE OR REPLACE PROCEDURE create_comment(
    p_review_id INT, 
    p_member_id INT, 
    p_comment_text TEXT, 
    p_parent_comment_id INT DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_review_author_id INT;
BEGIN
    -- Get review author to validate
    SELECT member_id INTO v_review_author_id FROM public.review WHERE id = p_review_id;

    -- Validation: If it's a top-level comment (no parent), author cannot comment on own review
    IF p_parent_comment_id IS NULL THEN
        IF v_review_author_id = p_member_id THEN
            RAISE EXCEPTION 'Review authors cannot create top-level comments on their own review. You may only reply to others.';
        END IF;
    END IF;

    -- Insert Comment
    INSERT INTO public.comment (review_id, member_id, comment_text, parent_comment_id, created_at)
    VALUES (p_review_id, p_member_id, p_comment_text, p_parent_comment_id, CURRENT_TIMESTAMP);
END;
$$;

-- ==============================================================================
-- 7. delete_comment (Procedure)
-- ==============================================================================
CREATE OR REPLACE PROCEDURE delete_comment(
    p_comment_id INT, 
    p_member_id INT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_author_id INT;
BEGIN
    -- Validation: Check if member is the author
    SELECT member_id INTO v_author_id FROM public.comment WHERE id = p_comment_id;
    
    IF v_author_id != p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own comments.';
    END IF;

    -- Delete Comment
    DELETE FROM public.comment WHERE id = p_comment_id;
END;
$$;

-- ==============================================================================
-- 8. get_sale_order_summary (Admin Function)
-- ==============================================================================
CREATE OR REPLACE FUNCTION get_sale_order_summary(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL,
    p_product_type VARCHAR DEFAULT NULL,
    p_gender CHAR(1) DEFAULT NULL,
    p_sort_by VARCHAR DEFAULT 'total_sales',
    p_sort_order VARCHAR DEFAULT 'DESC'
)
RETURNS TABLE (
    product_name VARCHAR,
    category VARCHAR,
    total_quantity NUMERIC,
    total_sales NUMERIC
) 
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        p.name AS product_name,
        p.product_type AS category,
        SUM(soi.quantity) AS total_quantity,
        SUM(soi.quantity * p.unit_price) AS total_sales
    FROM public.sale_order so
    JOIN public.member m ON so.member_id = m.id
    JOIN public.sale_order_item soi ON so.id = soi.sale_order_id
    JOIN public.product p ON soi.product_id = p.id
    WHERE 
        (p_start_date IS NULL OR so.order_datetime >= p_start_date) AND
        (p_end_date IS NULL OR so.order_datetime <= p_end_date + INTERVAL '1 day') AND
        (p_product_type IS NULL OR p.product_type = p_product_type) AND
        (p_gender IS NULL OR m.gender = p_gender)
    GROUP BY p.name, p.product_type
    ORDER BY 
        CASE WHEN p_sort_by = 'total_sales' AND p_sort_order = 'DESC' THEN SUM(soi.quantity * p.unit_price) END DESC,
        CASE WHEN p_sort_by = 'total_sales' AND p_sort_order = 'ASC' THEN SUM(soi.quantity * p.unit_price) END ASC,
        CASE WHEN p_sort_by = 'total_quantity' AND p_sort_order = 'DESC' THEN SUM(soi.quantity) END DESC,
        CASE WHEN p_sort_by = 'total_quantity' AND p_sort_order = 'ASC' THEN SUM(soi.quantity) END ASC;
END;
$$;