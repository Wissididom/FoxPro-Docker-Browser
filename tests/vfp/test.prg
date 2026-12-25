ON ERROR STRTOFILE(TRANSFORM(LINENO()) + ": " + MESSAGE() + CHR(13)+CHR(10), "result.txt", 1)
STRTOFILE(VERSION() + CHR(13)+CHR(10) + "printers: " + TRANSFORM(APRINTERS(la)) + CHR(13)+CHR(10), "result.txt")
CREATE TABLE fruit (name C(20), price N(8,2))
INSERT INTO fruit VALUES ("Apple", 1.25)
INSERT INTO fruit VALUES ("K" + CHR(228) + "se", 3.50)
CREATE REPORT fruit FROM fruit
REPORT FORM fruit TO PRINTER NOCONSOLE
SET DEVICE TO PRINTER
@ 5,5 SAY "Direct output" FONT "Arial", 12
SET DEVICE TO SCREEN
SET PRINTER TO
STRTOFILE("done" + CHR(13)+CHR(10), "result.txt", 1)
QUIT
