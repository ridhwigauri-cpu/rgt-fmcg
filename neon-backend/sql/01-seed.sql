--
-- PostgreSQL database dump
--

-- Dumped from database version 16.2
-- Dumped by pg_dump version 16.2


--
-- Data for Name: customers; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.customers VALUES (1, 'Rajesh Sharma', 'Sharma Kirana Store', '9810012345', 'Karol Bagh', 'R1', 'Shop 12, Ajmal Khan Road, Karol Bagh, Delhi', 50000, 0, NULL, 'Delhi', NULL, 1, '2026-12-01 16:49:22');
INSERT INTO public.customers VALUES (2, 'Anil Gupta', 'Gupta General Store', '9810012346', 'Rohini', 'R2', 'C-45, Sector 7, Rohini, Delhi', 40000, 1250, NULL, 'Delhi', NULL, 1, '2026-12-01 16:49:22');
INSERT INTO public.customers VALUES (3, 'Suresh Verma', 'Verma Dairy & Feed', '9810012347', 'Narela', 'R3', 'Main Bawana Road, Narela, Delhi', 80000, 0, NULL, 'Delhi', NULL, 1, '2026-12-01 16:49:22');
INSERT INTO public.customers VALUES (4, 'Harpreet Singh', 'Singh Provision Store', '9810012348', 'Pitampura', 'R2', 'B-9, Kohat Enclave, Pitampura, Delhi', 30000, 640, NULL, 'Delhi', NULL, 1, '2026-12-01 16:49:22');
INSERT INTO public.customers VALUES (5, 'Sunita Meena', 'Meena Mini Mart', '9810012349', 'Dwarka', 'R4', 'Plot 22, Sector 12, Dwarka, Delhi', 25000, 0, NULL, 'Delhi', NULL, 1, '2026-12-01 16:49:22');


--
-- Data for Name: ledger; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.ledger VALUES (1, 2, NULL, 'opening', 'debit', 1250, 'na', 'Opening balance', 'approved', 'system', '2026-12-01 16:49:22', 'system', '2026-12-01 16:49:22', NULL);
INSERT INTO public.ledger VALUES (2, 4, NULL, 'opening', 'debit', 640, 'na', 'Opening balance', 'approved', 'system', '2026-12-01 16:49:22', 'system', '2026-12-01 16:49:22', NULL);


--
-- Data for Name: notifications; Type: TABLE DATA; Schema: public; Owner: -
--



--
-- Data for Name: offers; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.offers VALUES (1, '₹100 off ₹2000+ order', 'Ek hi order me ₹2000 ya usse zyada par seedha ₹100 ki bachat.', 'flat', 100, 2000, NULL, NULL, NULL, NULL, 1, 'admin', '2026-12-01 16:49:22');
INSERT INTO public.offers VALUES (2, 'Dry Fruits par 5% off', 'Kaju, badam, kishmish aur akhrot par 5% instant discount.', 'category_percent', 5, 0, 'Dry Fruits', NULL, NULL, NULL, 1, 'admin', '2026-12-01 16:49:22');
INSERT INTO public.offers VALUES (3, 'Cattle Feed par 3% off', 'Dairy aur feed customers ke liye 3% discount.', 'category_percent', 3, 0, 'Cattle Feed', NULL, NULL, NULL, 1, 'admin', '2026-12-01 16:49:22');
INSERT INTO public.offers VALUES (4, '₹5000+ order par 10% off', 'Bade kirana order par 10% discount.', 'percent', 10, 5000, NULL, NULL, NULL, NULL, 1, 'admin', '2026-12-01 16:49:22');
INSERT INTO public.offers VALUES (5, 'Soya Badi 1kg par 5% off', 'Soya badi 1kg pack par extra 5% off.', 'product_percent', 5, 0, NULL, 13, NULL, NULL, 1, 'admin', '2026-12-01 16:49:22');


--
-- Data for Name: order_items; Type: TABLE DATA; Schema: public; Owner: -
--



--
-- Data for Name: orders; Type: TABLE DATA; Schema: public; Owner: -
--



--
-- Data for Name: otps; Type: TABLE DATA; Schema: public; Owner: -
--



--
-- Data for Name: products; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.products VALUES (1, 'RICE-SM-1KG', 'Sona Masoori Rice', 'Rice', 'RGT', '1 kg', 78, 72, 66, 250, 40, '1006', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (2, 'RICE-BAS-1KG', 'Basmati Rice Classic', 'Rice', 'RGT', '1 kg', 120, 110, 98, 180, 30, '1006', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (3, 'RICE-BAS-5KG', 'Basmati Rice Classic 5kg', 'Rice', 'RGT', '5 kg', 580, 545, 490, 60, 10, '1006', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (4, 'RICE-KOL-1KG', 'Kolam Rice', 'Rice', 'RGT', '1 kg', 68, 62, 56, 200, 30, '1006', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (5, 'ATTA-CHK-5KG', 'Chakki Fresh Atta 5kg', 'Atta & Flour', 'RGT', '5 kg', 270, 249, 225, 120, 20, '1101', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (6, 'ATTA-CHK-10KG', 'Chakki Fresh Atta 10kg', 'Atta & Flour', 'RGT', '10 kg', 530, 489, 450, 50, 10, '1101', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (7, 'MAIDA-1KG', 'Maida (Refined Flour)', 'Atta & Flour', 'RGT', '1 kg', 48, 44, 38, 150, 25, '1101', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (8, 'MAIDA-5KG', 'Maida 5kg', 'Atta & Flour', 'RGT', '5 kg', 230, 215, 190, 60, 10, '1101', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (9, 'SUJI-1KG', 'Suji / Rava', 'Suji & Besan', 'RGT', '1 kg', 55, 50, 44, 150, 25, '1103', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (10, 'SUJI-500G', 'Suji / Rava 500g', 'Suji & Besan', 'RGT', '500 g', 30, 28, 24, 100, 20, '1103', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (11, 'BESAN-1KG', 'Besan', 'Suji & Besan', 'RGT', '1 kg', 95, 88, 78, 90, 15, '1103', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (12, 'SOYA-200G', 'Soya Badi 200g', 'Soya Badi', 'RGT', '200 g', 40, 36, 30, 120, 20, '1904', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (13, 'SOYA-1KG', 'Soya Badi 1kg', 'Soya Badi', 'RGT', '1 kg', 175, 160, 140, 60, 10, '1904', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (14, 'GM-100G', 'Garam Masala 100g', 'Garam Masala & Spices', 'RGT', '100 g', 75, 68, 55, 100, 20, '0910', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (15, 'GM-500G', 'Garam Masala 500g', 'Garam Masala & Spices', 'RGT', '500 g', 340, 310, 260, 40, 10, '0910', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (16, 'HALDI-200G', 'Haldi Powder 200g', 'Garam Masala & Spices', 'RGT', '200 g', 45, 40, 32, 100, 20, '0910', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (17, 'MIRCH-200G', 'Lal Mirch Powder 200g', 'Garam Masala & Spices', 'RGT', '200 g', 85, 78, 64, 90, 20, '0910', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (18, 'DHANIA-200G', 'Dhania Powder 200g', 'Garam Masala & Spices', 'RGT', '200 g', 40, 36, 28, 90, 20, '0910', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (19, 'KAJU-250G', 'Kaju (Cashew) 250g', 'Dry Fruits', 'RGT', '250 g', 290, 265, 230, 40, 8, '0813', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (20, 'BADAM-250G', 'Badam (Almond) 250g', 'Dry Fruits', 'RGT', '250 g', 240, 219, 190, 40, 8, '0813', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (21, 'KISHMISH-250G', 'Kishmish (Raisin) 250g', 'Dry Fruits', 'RGT', '250 g', 100, 90, 75, 50, 10, '0813', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (22, 'AKHROT-250G', 'Akhrot (Walnut) 250g', 'Dry Fruits', 'RGT', '250 g', 320, 295, 260, 25, 5, '0813', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (23, 'OIL-MUST-1L', 'Mustard Oil 1L', 'FMCG', 'RGT', '1 L', 180, 169, 152, 80, 15, '1514', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (24, 'OIL-SUN-1L', 'Sunflower Oil 1L', 'FMCG', 'RGT', '1 L', 165, 155, 140, 80, 15, '1512', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (25, 'SUGAR-1KG', 'Sugar 1kg', 'FMCG', 'RGT', '1 kg', 50, 46, 41, 200, 30, '1701', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (26, 'SALT-1KG', 'Iodised Salt 1kg', 'FMCG', 'RGT', '1 kg', 25, 22, 18, 150, 25, '2501', 0, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (27, 'TEA-250G', 'Premium Tea 250g', 'FMCG', 'RGT', '250 g', 150, 135, 118, 70, 15, '0902', 5, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (28, 'DETERGENT-1KG', 'Detergent Powder 1kg', 'FMCG', 'RGT', '1 kg', 125, 110, 92, 60, 12, '3402', 18, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (29, 'SOAP-4', 'Bathing Soap (Pack of 4)', 'FMCG', 'RGT', '4 pcs', 140, 125, 105, 50, 10, '3401', 18, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (30, 'BISCUIT-FP', 'Glucose Biscuit Family Pack', 'FMCG', 'RGT', '1 pkt', 60, 55, 46, 100, 20, '1905', 18, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (31, 'CF-PELLET-50KG', 'Cattle Feed Pellet 50kg', 'Cattle Feed', 'RGT', '50 kg', 1350, 1250, 1120, 40, 8, '2309', 0, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (32, 'CF-MASH-50KG', 'Cattle Feed Mash 50kg', 'Cattle Feed', 'RGT', '50 kg', 1300, 1200, 1080, 35, 8, '2309', 0, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (33, 'CF-MIN-5KG', 'Mineral Mixture 5kg', 'Cattle Feed', 'RGT', '5 kg', 460, 420, 370, 30, 6, '2309', 0, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');
INSERT INTO public.products VALUES (34, 'CF-CALF-25KG', 'Calf Starter Feed 25kg', 'Cattle Feed', 'RGT', '25 kg', 900, 830, 740, 20, 5, '2309', 0, 1, '2026-12-01 16:49:22', '2026-12-01 16:49:22');


--
-- Data for Name: sessions; Type: TABLE DATA; Schema: public; Owner: -
--



--
-- Data for Name: settings; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.settings VALUES ('company_name', 'RGT Consumer Products (OPC) Pvt Ltd');
INSERT INTO public.settings VALUES ('brand_name', 'RGT The Smart Choice');
INSERT INTO public.settings VALUES ('gstin', '');
INSERT INTO public.settings VALUES ('pan', '');
INSERT INTO public.settings VALUES ('address', '');
INSERT INTO public.settings VALUES ('state', 'Delhi');
INSERT INTO public.settings VALUES ('phone', '');
INSERT INTO public.settings VALUES ('email', '');
INSERT INTO public.settings VALUES ('invoice_prefix', 'RGT');
INSERT INTO public.settings VALUES ('invoice_next', '1');
INSERT INTO public.settings VALUES ('bank_name', '');
INSERT INTO public.settings VALUES ('bank_account', '');
INSERT INTO public.settings VALUES ('bank_ifsc', '');
INSERT INTO public.settings VALUES ('upi_id', '');
INSERT INTO public.settings VALUES ('terms', 'Goods ek baar bikne ke baad wapas nahi honge. Payment 15 din me karein.');
INSERT INTO public.settings VALUES ('whatsapp_number', '');


--
-- Data for Name: stock_movements; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.stock_movements VALUES (1, 1, 250, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (2, 2, 180, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (3, 3, 60, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (4, 4, 200, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (5, 5, 120, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (6, 6, 50, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (7, 7, 150, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (8, 8, 60, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (9, 9, 150, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (10, 10, 100, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (11, 11, 90, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (12, 12, 120, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (13, 13, 60, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (14, 14, 100, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (15, 15, 40, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (16, 16, 100, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (17, 17, 90, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (18, 18, 90, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (19, 19, 40, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (20, 20, 40, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (21, 21, 50, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (22, 22, 25, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (23, 23, 80, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (24, 24, 80, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (25, 25, 200, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (26, 26, 150, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (27, 27, 70, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (28, 28, 60, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (29, 29, 50, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (30, 30, 100, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (31, 31, 40, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (32, 32, 35, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (33, 33, 30, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');
INSERT INTO public.stock_movements VALUES (34, 34, 20, 'purchase', NULL, NULL, 'Opening stock', 'system', '2026-12-01 16:49:22');


--
-- Data for Name: stock_verifications; Type: TABLE DATA; Schema: public; Owner: -
--



--
-- Data for Name: targets; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.targets VALUES (1, NULL, '2026-12-01', 50000, 'admin', '2026-12-01 16:49:22');


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.users VALUES (1, 'admin', 'RGT Admin', 'admin', '9000000000', 'be05f83aaa511544$391f9aee66da7a293d3320988683399eea170662004d86ff5c9fd1c213ff2f13', NULL, 1, '2026-12-01 16:49:22');
INSERT INTO public.users VALUES (2, 'executive', 'Ravi Kumar', 'ravi', '9000000001', '19cc8766b5cfd0e9$279d58107cd8d40cc039d4605571a4fce5a759b51fcd0db6cd4bd3634feed495', NULL, 1, '2026-12-01 16:49:22');
INSERT INTO public.users VALUES (3, 'executive', 'Sunil Yadav', 'sunil', '9000000002', 'dc3d676f4b2b5298$f5da398a421d42a6a19e2f991f1c9dd7ce222e970f6d7216c59c2ca35c5cb28a', NULL, 1, '2026-12-01 16:49:22');
INSERT INTO public.users VALUES (4, 'customer', 'Rajesh Sharma', NULL, '9810012345', NULL, 1, 1, '2026-12-01 16:49:22');
INSERT INTO public.users VALUES (5, 'customer', 'Anil Gupta', NULL, '9810012346', NULL, 2, 1, '2026-12-01 16:49:22');
INSERT INTO public.users VALUES (6, 'customer', 'Suresh Verma', NULL, '9810012347', NULL, 3, 1, '2026-12-01 16:49:22');
INSERT INTO public.users VALUES (7, 'customer', 'Harpreet Singh', NULL, '9810012348', NULL, 4, 1, '2026-12-01 16:49:22');
INSERT INTO public.users VALUES (8, 'customer', 'Sunita Meena', NULL, '9810012349', NULL, 5, 1, '2026-12-01 16:49:22');


--
-- Name: customers_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.customers_id_seq', 5, true);


--
-- Name: ledger_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.ledger_id_seq', 2, true);


--
-- Name: notifications_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.notifications_id_seq', 1, false);


--
-- Name: offers_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.offers_id_seq', 5, true);


--
-- Name: order_items_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.order_items_id_seq', 1, false);


--
-- Name: orders_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.orders_id_seq', 1, false);


--
-- Name: otps_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.otps_id_seq', 1, false);


--
-- Name: products_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.products_id_seq', 34, true);


--
-- Name: stock_movements_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.stock_movements_id_seq', 34, true);


--
-- Name: stock_verifications_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.stock_verifications_id_seq', 1, false);


--
-- Name: targets_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.targets_id_seq', 1, true);


--
-- Name: users_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.users_id_seq', 8, true);


--
-- PostgreSQL database dump complete
--

