CREATE TABLE IF NOT EXISTS public.review
(
    id serial NOT NULL,
    member_id integer NOT NULL,
    product_id integer NOT NULL,
    rating integer NOT NULL,
    review_text text NOT NULL,
    updated_at timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
    creation_at timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_review_id PRIMARY KEY (id),
    CONSTRAINT unique_member_product_review UNIQUE (member_id, product_id)
);

CREATE TABLE IF NOT EXISTS public.comment
(
    id serial NOT NULL,
    review_id integer NOT NULL,
    member_id integer NOT NULL,
    comment_text text NOT NULL,
    parent_comment_id integer,
    created_at timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_comment_id PRIMARY KEY (id)
);

ALTER TABLE public.review
    ADD CONSTRAINT fk_review_member_id FOREIGN KEY (member_id)
    REFERENCES public.member (id) ON DELETE CASCADE;

ALTER TABLE public.review
    ADD CONSTRAINT fk_review_product_id FOREIGN KEY (product_id)
    REFERENCES public.product (id) ON DELETE NO ACTION;

ALTER TABLE public.comment
    ADD CONSTRAINT fk_comment_review_id FOREIGN KEY (review_id)
    REFERENCES public.review (id) ON DELETE CASCADE;

ALTER TABLE public.comment
    ADD CONSTRAINT fk_comment_member_id FOREIGN KEY (member_id)
    REFERENCES public.member (id) ON DELETE NO ACTION;

ALTER TABLE public.comment
    ADD CONSTRAINT fk_comment_parent_id FOREIGN KEY (parent_comment_id)
    REFERENCES public.comment (id) ON DELETE CASCADE;

-- ALTER TABLE public.review RENAME COLUMN last_updated TO updated_at;

-- ALTER TABLE public.review RENAME COLUMN creation_date TO created_at;