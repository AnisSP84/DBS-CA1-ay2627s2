# HydroMax Shop – ST0525 Database Systems CA1

An online shopping web application (Node.js + Express + PostgreSQL) for stainless steel bottles. This submission adds three features to the starter code:

1. **Review management** – members review products they have received.
2. **Comment management** – members comment on reviews and reply to each other in threads.
3. **Admin dashboard** – a sales order summary with filtering, sorting, grouping and CSV export.

All validation and business rules are implemented in **PostgreSQL stored procedures and functions**, so they apply whether they are called from the web application or directly from pgAdmin. The Node.js layer only passes data through and shows the database's messages.

---

## Prerequisites

- Node.js 18 or newer, and npm
- PostgreSQL and pgAdmin 4 (the module's `ecommerce_db_restore.sql` was created with PostgreSQL 18, so use PostgreSQL 17 or newer)

---

## 1. Set up the database

Create an empty database named **`ecommerce`** in pgAdmin, then choose **one** option.

### Option A (easiest): run one script

`ecommerce/SetupDatabase.sql` builds the whole database in one run: all tables (including `review` and `comment`), the sample data, and all 8 functions and procedures. It works on any recent PostgreSQL version.

1. In pgAdmin, right-click the `ecommerce` database and choose **Query Tool**.
2. Click the **Open File** (folder) icon, choose `ecommerce/SetupDatabase.sql`, then click **Execute** (the play button, or F5).

Or from a terminal:

```bash
psql -U postgres -d ecommerce -f ecommerce/SetupDatabase.sql
```

The script drops and recreates every table, so run it on an empty database. Every sample member's password is `Password1!`.

### Option B: restore the submitted backup

The backup file inside `YourName_Db.zip` contains everything: the 5 starter tables with data, the new `review` and `comment` tables, and all 8 functions and procedures.

Right-click the `ecommerce` database → **Restore…** → select the backup file → **Restore**.

### Option C: build it on top of the module's database

1. Restore the module's original `ecommerce_db_restore.sql` into the `ecommerce` database.
2. In the Query Tool, run the two `CREATE TABLE` statements at the bottom of `ecommerce/CreateDbTable.sql` (`public.review` and `public.comment`, everything after the second `-- CREATE TABLES` heading).
3. Run the whole of `ecommerce/functions_&_stored_procedures.sql`.

> Do not run the complete `CreateDbTable.sql` on a database that already has data. It drops and recreates every table. If you build the database from `CreateDbTable.sql` and the original `SeedData.sql`, the seed file's password hash belongs to the password `password` (not `Password1!`).

### Check the database is ready

```sql
SELECT routine_name FROM information_schema.routines
WHERE routine_schema = 'public' ORDER BY routine_name;
```

This should return 8 rows: `create_comment`, `create_review`, `delete_comment`, `delete_review`, `get_comments`, `get_reviews`, `get_sale_order_summary`, `update_review`.

---

## 2. Configure the environment

Create a file named `.env` inside the `ecommerce` folder (it is not committed to GitHub):

```dotenv
PORT=3000
DB_HOST=localhost
DB_PORT=5432
DB_USER=postgres
DB_PASSWORD=your_postgres_password
DB_NAME=ecommerce
JWT_SECRET=any_secret_text
JWT_EXPIRES_IN=24h
```

---

## 3. Install and run

```bash
cd ecommerce
npm install
npm run dev
```

The console should print `Server running on http://localhost:3000`. Open <http://localhost:3000> in a browser. (`npm start` runs the app without auto-restart.)

---

## 4. Log in

| Username | Password | Role | Goes to |
|---|---|---|---|
| `admin` | `Password1!` | Admin | Sales order summary dashboard |
| `johnsmith` | `Password1!` | User | Products page |
| `janetaylor` | `Password1!` | User | Products page |

Every seeded member (`mikewong`, `sarahlee`, …) uses the same password. New members can register at `/auth/register`.

---

## 5. Try the features

| Feature | Where | What to try |
|---|---|---|
| Create a review | Products page → **Write a Review** (`/review/create`) | As `johnsmith`, review *HydroMax Matte Black 500ml* (he has a COMPLETED order for it). |
| My reviews | `/review/retrieve/all` | See your reviews, then use **Update** and **Delete**. |
| Comments and replies | Products page → **View Reviews** (`/product/retrieve?id=11`) | As `janetaylor`, comment on John's review. As `johnsmith`, reply to her comment. |
| Rules in action | Same pages | Review a product you never ordered, review twice, comment on your own review, or delete someone else's comment. The database's error message is shown. |
| Admin dashboard | Log in as `admin` (`/admin/dashboard/salesOrderSummary`) | Set the dates to **01/01/2025 – 10/01/2025** and press **Search**. Then try **Group By**, **Age Group** and **Export CSV**. |

The seeded orders are from January to May 2025, so the dashboard's default "last 6 months" range shows nothing until the dates are changed.

---

## Business rules (enforced in the database)

| Area | Rule |
|---|---|
| Review | Only for a product the member has ordered, and only after one of those orders is `COMPLETED`. |
| Review | Rating is 1–5, text cannot be empty, and a member can review a product once. |
| Review | A member can update or delete only their own reviews. Deleting a review deletes its comments. |
| Comment | Any member except the review's author can add a top-level comment. |
| Comment | The review's author cannot add a top-level comment on their own review, but can reply to other members' comments. |
| Comment | A reply must belong to the same review as the comment it replies to. Threads can be any depth. |
| Comment | A member can delete only their own comments. Deleting a comment deletes its replies. |

---

## Database design

Two tables were added to the 5 starter tables (`member`, `member_role`, `product`, `sale_order`, `sale_order_item`), which were not changed.

**`review`**: `id` (PK), `member_id` (FK), `product_id` (FK), `rating` (1–5 check), `review_text`, `last_updated`. A `UNIQUE (member_id, product_id)` constraint allows one review per member per product.

**`comment`**: `id` (PK), `review_id` (FK, `ON DELETE CASCADE`), `member_id` (FK), `parent_comment_id` (self-referencing FK, `ON DELETE CASCADE`, `NULL` for a top-level comment), `comment_text`, `created_at`.

`review` has no `sale_order_id`. An order belongs to exactly one member, so storing both would create a transitive dependency and break third normal form. The "must have a completed order" rule is checked in `create_review` instead.

### Functions and procedures

| Name | Type | Purpose |
|---|---|---|
| `create_review(member, product, rating, text)` | Procedure | Create a review after validating the order, rating, text and duplicates. |
| `update_review(review, member, rating, text)` | Procedure | Update the member's own review. |
| `delete_review(review, member)` | Procedure | Delete the member's own review and its comments. |
| `get_reviews(member)` | Function | All of a member's reviews, newest first. |
| `create_comment(member, review, parent, text)` | Procedure | Add a top-level comment (`parent` is NULL) or a reply. |
| `get_comments(review)` | Function | All comments and replies of a review, parents before replies. |
| `delete_comment(comment, member)` | Procedure | Delete the member's own comment and its replies. |
| `get_sale_order_summary(...)` | Function | Joins member, sale_order, sale_order_item and product. Filters: dates, category, gender, status, age group. Sorting, and grouping by product, category, customer, gender, age group or status. |

### Assumptions

- One review per member per product.
- Reply depth is unlimited; deleting a comment also deletes its replies.
- Only a comment's own author can delete it (the review author and admins cannot delete other members' comments).
- Age is the current year minus the birth year, grouped as Under 25, 25-34, 35-44 and 45 and above.
- Revenue is quantity × unit price. Cancelled orders are included unless filtered by status.

---

## Project structure

```
ecommerce/
├── app.js                     Express app, registers routes and pages
├── CreateDbTable.sql          Starter tables plus the review and comment tables
├── SeedData.sql               Starter seed data
├── SetupDatabase.sql          Tables, sample data and functions in one script
├── functions_&_stored_procedures.sql   All 8 functions and procedures
├── config/database.js         PostgreSQL connection
├── middleware/auth.js         verifyToken and verifyAdmin
├── routes/                    auth, products, reviews, comments, admin
├── controllers/               Handle requests and responses
├── models/                    Call the database functions
├── utils/helpers.js           Shared input and error helpers
└── public/                    Front-end pages (HTML, CSS, JS)
    ├── auth/                  Login and register
    ├── product/retrieve/      Product list, single product, reviews and comments
    ├── review/                Create, retrieve all, update and delete review pages
    └── admin/dashboard/salesOrderSummary/   Admin dashboard
```

Requests flow as: page script → route → (middleware) → controller → model → PostgreSQL function.

### API endpoints

| Method | Endpoint | Access | Database call |
|---|---|---|---|
| POST | `/api/auth/login`, `/api/auth/register` | Public | – |
| GET | `/api/product/retrieve/all`, `/api/product/retrieve/:id` | Logged in | – |
| POST | `/api/review/create` | Logged in | `create_review` |
| GET | `/api/review/retrieve/all` | Logged in | `get_reviews` |
| PUT | `/api/review/update/:id` | Logged in | `update_review` |
| DELETE | `/api/review/delete/:id` | Logged in | `delete_review` |
| POST | `/api/comment/create` | Logged in | `create_comment` |
| GET | `/api/comment/retrieve/:reviewId` | Logged in | `get_comments` |
| DELETE | `/api/comment/delete/:id` | Logged in | `delete_comment` |
| GET | `/api/admin/dashboard/salesOrderSummary` | Admin only | `get_sale_order_summary` |

The member id used for every review and comment action comes from the login token, never from the request body.
