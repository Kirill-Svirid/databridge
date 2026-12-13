-- Genre definition

CREATE TABLE [Genre]
(
    [genre_id] INTEGER  NOT NULL,
    [genre_name] NVARCHAR(120),
    CONSTRAINT [PK_Genre] PRIMARY KEY  ([genre_id])
);

CREATE UNIQUE INDEX [IPK_Genre] ON [Genre]([genre_id]);


INSERT INTO Genre (genre_id,genre_name) VALUES
	 (1,'Rock'),
	 (2,'Jazz'),
	 (3,'Metal'),
	 (4,'Alternative & Punk'),
	 (5,'Rock And Roll'),
	 (6,'Blues'),
	 (7,'Latin'),
	 (8,'Reggae'),
	 (9,'Pop'),
	 (10,'Soundtrack');
INSERT INTO Genre (genre_id,genre_name) VALUES
	 (11,'Bossa Nova'),
	 (12,'Easy Listening'),
	 (13,'Heavy Metal'),
	 (14,'R&B/Soul'),
	 (15,'Electronica/Dance'),
	 (16,'World'),
	 (17,'Hip Hop/Rap'),
	 (18,'Science Fiction'),
	 (19,'TV Shows'),
	 (20,'Sci Fi & Fantasy');
INSERT INTO Genre (genre_id,genre_name) VALUES
	 (21,'Drama'),
	 (22,'Comedy'),
	 (23,'Alternative'),
	 (24,'Classical'),
	 (25,'Opera'),
     (26,'Metal');
