# SUV needs the dose and the image on the same clock. The dose is recorded at
# injection; images are usually decay-corrected to the scan start.

test_that("dose is decayed from injection to the image decay-correction time", {
  # Siemens static from IDC: injection 6101 s before TimeZero (scan start),
  # image decay-corrected to TimeZero, F-18.
  d <- dose_decay_factor(0, -6101, 6586.2, TRUE)
  expect_true(d$applied)
  expect_equal(d$factor, 2^(-6101 / 6586.2))
  expect_equal(d$factor, 0.526, tolerance = 1e-3)
})

test_that("no change when the image is decay-corrected to injection", {
  expect_equal(dose_decay_factor(0, 0, 6586.2, TRUE)$factor, 1)
  expect_equal(dose_decay_factor(-300, -300, 6586.2)$factor, 1)
})

test_that("no change when timing is missing, uncorrected or implausible", {
  expect_equal(dose_decay_factor(NULL, -6101, 6586.2)$factor, 1)
  expect_equal(dose_decay_factor(0, NA, 6586.2)$factor, 1)
  expect_equal(dose_decay_factor(0, -6101, NULL)$factor, 1)
  expect_equal(dose_decay_factor(0, -6101, 6586.2, FALSE)$factor, 1)
  expect_equal(dose_decay_factor(0, 600, 6586.2)$factor, 1)      # before injection
  expect_equal(dose_decay_factor(0, -90000, 6586.2)$factor, 1)   # > 24 h
  expect_false(dose_decay_factor(0, -6101, NULL)$applied)
})

test_that("timing fields propagated in _tacs.json are read", {
  root <- withr::local_tempdir()
  dir <- file.path(root, "sub-01", "pet")
  dir.create(dir, recursive = TRUE)
  readr::write_tsv(tibble::tibble(frame_start = 0, frame_end = 600, TAC = 1),
                   file.path(dir, "sub-01_desc-preproc_tacs.tsv"))
  jsonlite::write_json(list(InjectedRadioactivity = 300, InjectedRadioactivityUnits = "MBq",
                            ImageDecayCorrectionTime = 0, InjectionStart = -6101,
                            RadionuclideHalfLife = 6586.2),
                       file.path(dir, "sub-01_desc-preproc_tacs.json"), auto_unbox = TRUE)
  m <- extract_pet_metadata_from_tacs_json(root, "sub-01/pet/sub-01_desc-preproc_tacs.tsv")
  expect_equal(m$InjectionStart, -6101)
  expect_equal(m$ImageDecayCorrectionTime, 0)
  expect_equal(m$RadionuclideHalfLife, 6586.2)
})

test_that("lookup_pet_info and lookup_pet_time_zero agree on the matched run", {
  study <- tibble::tibble(sub = c("01", "02"), ses = c("a", "a"),
                          petinfo = list(list(TimeZero = "08:00:00", InjectionStart = -10),
                                         list(TimeZero = "09:00:00", InjectionStart = -6101)))
  attrs <- list(sub = "02", ses = "a")
  expect_equal(lookup_pet_info(study, attrs)$InjectionStart, -6101)
  expect_equal(lookup_pet_time_zero(study, attrs), "09:00:00")
  expect_null(lookup_pet_info(study, list(sub = "03")))
  expect_null(lookup_pet_info(NULL, attrs))
})
