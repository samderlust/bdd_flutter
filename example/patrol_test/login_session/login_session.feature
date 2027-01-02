Feature: Login session
  Leaves the app, which only a native test can do. The login flow itself is
  covered in integration_test/login_journey.

  Scenario: Stay logged in after going to the home screen
    Given I am logged in as "test@test.com" with password "password"
    When I leave the app and come back
    Then I see "Welcome, Test User!"
